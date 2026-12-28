require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  test "redirects unauthenticated visitors away from the game" do
    get messages_url
    assert_redirected_to root_url
    follow_redirect!
    assert_response :success
    assert_select "h1", text: /20 Questions/
    assert_select "label", text: "Username"
  end

  test "rejects unauthenticated message posts" do
    assert_no_difference("Message.count") do
      post messages_url, params: { message: { content: "yes" } }
    end
    assert_redirected_to root_url
  end

  test "renders the empty start screen for a signed-in player" do
    sign_in
    get messages_url
    assert_response :success
    assert_select "title", text: "20 Questions"
    assert_select "meta[name=viewport][content=?]", "width=device-width, initial-scale=1, viewport-fit=cover, interactive-widget=resizes-content"
    assert_select "html[data-theme=retro]"
    assert_select "h1", text: /20 Questions/
    assert_select "a", text: "New Game"
    assert_select "button", text: "Log out"
    assert_select "#start-card"
    assert_select "p", text: "Think of anything — I'll try to guess it in 20 yes/no questions."
    assert_select "button", text: "I'm ready, start!"
    assert_select "#game-progress", text: /Question 0 \/ 20/
    assert_select "progress[max='20']"
    assert_no_match(/Wanna play 20 questions/, response.body)
    assert_no_match(/Message was successfully created/, response.body)
    assert_no_match(/female-icon-niki/, response.body)
  end

  test "starts the game with question 1 and no canned greeting turn" do
    sign_in
    stub_openrouter("Is it alive?")

    assert_difference("Message.count", 1) do
      post start_messages_url
    end

    assert_redirected_to messages_url
    follow_redirect!
    assert_response :success
    assert_equal "assistant", Message.order(:created_at).last.role
    assert_equal "Is it alive?", Message.order(:created_at).last.content
    assert_select "#start-card", count: 0
    assert_includes response.body, "Is it alive?"
    assert_select "#game-progress", text: /Question 1 \/ 20/
    assert_select "button", text: "Yes"
    assert_select "button", text: "No"
    assert_select "button", text: "Sometimes"
    assert_select "button", text: "Don't know"
    assert_select "button", text: "You got it!"
    assert_select "button", text: "Wrong guess"

    assert_requested :post, OPENROUTER_CHAT_URL do |request|
      body = JSON.parse(request.body)
      system_prompt = body["messages"].find { |message| message["role"] == "system" }["content"]
      system_prompt.include?("question 1 of 20") &&
        body["messages"].any? { |message| message["role"] == "user" && message["content"] == "I'm ready, start!" }
    end
  end

  test "returns a turbo stream when starting the game" do
    sign_in
    stub_openrouter("Is it alive?")

    post start_messages_url, as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_match(/turbo-stream/, response.body)
    assert_match(/Is it alive\?/, response.body)
    assert_match(/Question 1 \/ 20/, response.body)
  end

  test "redirects to the plain messages page after posting a question" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter("Is it bigger than a breadbox?")

    post messages_url, params: { message: { content: "yes" } }

    assert_response :redirect
    assert_equal "http://www.example.com/messages", response.location
    assert_equal "/messages", URI.parse(response.location).path
    assert_no_match(/ActiveRecord/, response.location)
  end

  test "posts a question to OpenRouter and saves the parsed reply" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter("Is it bigger than a breadbox?")

    assert_difference("Message.count", 2) do
      post messages_url, params: { message: { content: "yes" } }
    end

    assert_response :redirect
    assert_equal messages_url, response.location
    follow_redirect!
    assert_response :success
    user_message, assistant_message = Message.order(:created_at).last(2)
    assert_equal "user", user_message.role
    assert_equal "yes", user_message.content
    assert user_message.session_id.present?
    assert_not_equal "1", user_message.session_id
    assert_equal "assistant", assistant_message.role
    assert_equal "Is it bigger than a breadbox?", assistant_message.content
    assert_equal user_message.session_id, assistant_message.session_id
    assert_includes response.body, "Is it bigger than a breadbox?"
    assert_select "#game-progress", text: /Question 2 \/ 20/

    assert_requested :post, OPENROUTER_CHAT_URL do |request|
      body = JSON.parse(request.body)
      request.headers["Authorization"].to_s.start_with?("Bearer ") &&
        request.headers["Content-Type"].to_s.include?("application/json") &&
        body["model"] == "google/gemma-4-26b-a4b-it:free" &&
        body["messages"].is_a?(Array) &&
        body["messages"].any? { |message| message["role"] == "user" && message["content"] == "yes" }
    end
  end

  test "returns a turbo stream with the player answer and AI reply" do
    sign_in
    start_game("Is it a living thing?")
    stub_openrouter("Is it bigger than a breadbox?")

    post messages_url, params: { message: { content: "Yes" } }, as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_match(/turbo-stream/, response.body)
    assert_match(/>Yes</, response.body)
    assert_match(/Is it bigger than a breadbox\?/, response.body)
    assert_match(/Question 2 \/ 20/, response.body)
    assert_select "#end-card", count: 0
    assert_select "#quick-replies button", text: "Yes"
  end

  {
    "Is it a living thing?" => "Yes",
    "Is it a bicycle?" => "Yes",
    "Is it an animal?" => "Yes",
    "Is it the sun?" => "Yes",
    "Are you thinking of a bicycle?" => "y",
    "My guess is a bicycle." => "yeah",
    "I'm guessing a bicycle." => "yep",
    "I am guessing a bicycle." => "Yes"
  }.each do |question, answer|
    test "#{answer} to #{question} on turn one asks the next question" do
      sign_in
      start_game(question)
      follow_redirect!
      assert_select "#game-progress", text: /Question 1 \/ 20/

      ["Yes", "No", "Sometimes", "Don't know", "You got it!", "Wrong guess"].each do |reply|
        assert_select "#quick-replies form[action=?][method=post]", messages_path do
          assert_select "input[name=?][value=?]", "message[content]", reply
          assert_select "button:not([disabled])", text: reply
        end
      end

      stub_openrouter("Does it live in water?")
      assert_difference("Message.where(role: 'assistant').count", 1) do
        assert_difference("Message.where(role: 'user').count", 1) do
          post messages_url, params: { message: { content: answer } }
        end
      end

      assert_redirected_to messages_url
      follow_redirect!
      assert_response :success
      assert_equal [answer, "Does it live in water?"], Message.order(:created_at, :id).last(2).map(&:content)
      assert_select "#game-progress", text: /Question 2 \/ 20/
      assert_select "#end-card", count: 0
      assert_select "#quick-replies button:not([disabled])", text: "Yes"
      assert_select "#answer-form"
      assert_requested :post, OPENROUTER_CHAT_URL, times: 2
    end
  end

  test "builds a fresh prompt with the live question count and prior questions" do
    sign_in
    stub_request(:post, OPENROUTER_CHAT_URL).to_return(
      {
        status: 200,
        body: { "choices" => [{ "message" => { "content" => "Is it alive?" } }] }.to_json,
        headers: { "Content-Type" => "application/json" }
      },
      {
        status: 200,
        body: { "choices" => [{ "message" => { "content" => "Is it a mammal?" } }] }.to_json,
        headers: { "Content-Type" => "application/json" }
      }
    )

    post start_messages_url
    post messages_url, params: { message: { content: "Yes" } }

    prompts = []
    assert_requested :post, OPENROUTER_CHAT_URL, times: 2 do |request|
      body = JSON.parse(request.body)
      prompts << body["messages"].find { |message| message["role"] == "system" }["content"]
      true
    end

    assert prompts.first.include?("question 1 of 20")
    assert prompts.last.include?("question 2 of 20")
    assert prompts.last.include?("Is it alive?")
    assert prompts.last.include?("Do not repeat any question already asked")
  end

  test "accepts a one-tap quick reply" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter("Does it live in water?")

    post messages_url, params: { message: { content: "Sometimes" } }

    follow_redirect!
    assert_includes response.body, "Sometimes"
    assert_includes response.body, "Does it live in water?"
    assert_equal "Sometimes", Message.where(role: "user").order(:created_at).last.content
  end

  test "marks the game won when the player confirms the guess" do
    sign_in
    start_game("Is it alive?")
    follow_redirect!
    assert_select "#quick-replies button:not([disabled])", text: "You got it!"

    assert_no_difference("Message.where(role: 'assistant').count") do
      post messages_url, params: { message: { content: "You got it!" } }
    end

    follow_redirect!
    assert_select "#end-card", text: /Guessed in 1 questions!/
    assert_select "button", text: "Play Again"
    assert_select "#quick-replies", count: 0
    assert_select "#answer-form", count: 0
    assert_requested :post, OPENROUTER_CHAT_URL, times: 1
  end

  ["No", "Yes", "y", "yeah", "yep", "Wrong guess"].each do |final_answer|
    test "#{final_answer} loses at the question limit after wrong guesses keep playing" do
      sign_in
      start_game("Is it a bicycle?")

      2.upto(20) do |number|
        stub_openrouter("Is it an animal #{number}?")
        assert_difference("Message.where(role: 'assistant').count", 1) do
          post messages_url, params: { message: { content: "Wrong guess" } }
        end

        assert_redirected_to messages_url
        follow_redirect!
        assert_select "#game-progress", text: /Question #{number} \/ 20/
        assert_select "#end-card", count: 0
        assert_select "#quick-replies button:not([disabled])", text: "Wrong guess"
      end

      assert_no_difference("Message.where(role: 'assistant').count") do
        assert_difference("Message.where(role: 'user').count", 1) do
          post messages_url, params: { message: { content: final_answer } }
        end
      end

      follow_redirect!
      assert_select "#end-card", text: /You stumped the bot after 20 questions!/
      assert_select "button", text: "Play Again"
      assert_select "#quick-replies", count: 0
      assert_select "#answer-form", count: 0
      assert_requested :post, OPENROUTER_CHAT_URL, times: 20
    end
  end

  test "keeps the player answer and shows retry when OpenRouter returns 5xx" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter("upstream failed", status: 502)

    log = capture_rails_log do
      assert_difference("Message.count", 1) do
        post messages_url, params: { message: { content: "yes" } }
      end
    end

    assert_redirected_to messages_url
    follow_redirect!
    assert_response :success
    assert_select "[role=alert]", text: /Sorry, I couldn't get a reply just now. Please try again./
    assert_select "button", text: "Retry"
    assert_equal "yes", Message.where(role: "user").order(:created_at).last.content
    assert_match(/Chat request failed/, log)
    assert_no_match(/#{Regexp.escape(ENV.fetch("OPENROUTER_API_KEY"))}/, log)
    assert_no_match(/Authorization/i, log)
  end

  test "keeps the player answer and shows retry when OpenRouter returns 429" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter("rate limited", status: 429)

    assert_difference("Message.count", 1) do
      post messages_url, params: { message: { content: "No" } }
    end

    follow_redirect!
    assert_select "[role=alert]", text: /Sorry, I couldn't get a reply just now. Please try again./
    assert_select "button", text: "Retry"
    assert_equal "No", Message.where(role: "user").order(:created_at).last.content
  end

  test "shows a friendly error when the OpenRouter request times out" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter_timeout

    log = capture_rails_log do
      assert_difference("Message.count", 1) do
        post messages_url, params: { message: { content: "yes" } }
      end
    end

    assert_redirected_to messages_url
    follow_redirect!
    assert_response :success
    assert_select "[role=alert]", text: /Sorry, I couldn't get a reply just now. Please try again./
    assert_select "button", text: "Retry"
    assert_match(/Chat request failed/, log)
    assert_no_match(/#{Regexp.escape(ENV.fetch("OPENROUTER_API_KEY"))}/, log)
    assert_no_match(/Authorization/i, log)
  end

  test "retries the same answer without duplicating the player message" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter("upstream failed", status: 502)
    post messages_url, params: { message: { content: "yes" } }
    user_count = Message.where(role: "user", content: "yes").count

    stub_openrouter("Is it a mammal?")
    assert_difference("Message.where(role: 'assistant').count", 1) do
      post retry_messages_url
    end

    follow_redirect!
    assert_equal user_count, Message.where(role: "user", content: "yes").count
    assert_includes response.body, "Is it a mammal?"
    assert_select "button", text: "Retry", count: 0
  end

  test "returns a turbo stream error with retry when OpenRouter fails" do
    sign_in
    start_game("Is it alive?")
    stub_openrouter("upstream failed", status: 503)

    post messages_url, params: { message: { content: "Yes" } }, as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_match(/Retry/, response.body)
    assert_match(/Sorry, I couldn't get a reply just now/, response.body)
    assert_equal "Yes", Message.where(role: "user").order(:created_at).last.content
  end

  test "clears only the current browser session chat history" do
    sign_in
    start_game("Is it alive?")
    current_session_id = Message.order(:created_at).last.session_id
    assert Message.where(session_id: current_session_id).exists?
    fixture_count = Message.where(session_id: "1").count
    assert fixture_count.positive?

    delete destroy_messages_url

    assert_redirected_to messages_url
    assert_equal 0, Message.where(session_id: current_session_id).count
    assert_equal fixture_count, Message.where(session_id: "1").count
    follow_redirect!
    assert_select "#start-card"
  end

  test "each browser session keeps its own game" do
    first = open_session
    second = open_session

    [first, second].each do |browser|
      browser.post user_sessions_path, params: { user: { name: users(:player).name, password: "password" } }
    end

    stub_request(:post, OPENROUTER_CHAT_URL).to_return do |request|
      last_user_message = JSON.parse(request.body)["messages"].reverse.find { |message| message["role"] == "user" }
      reply = if last_user_message["content"].include?("alpha")
        "First visitor question?"
      elsif last_user_message["content"].include?("beta")
        "Second visitor question?"
      else
        "Opening question?"
      end
      {
        status: 200,
        body: { "choices" => [{ "message" => { "content" => reply } }] }.to_json,
        headers: { "Content-Type" => "application/json" }
      }
    end

    first.post start_messages_url
    second.post start_messages_url
    first.post messages_url, params: { message: { content: "alpha thought" } }
    second.post messages_url, params: { message: { content: "beta thought" } }

    first.get messages_url
    second.get messages_url

    assert_includes first.response.body, "alpha thought"
    assert_includes first.response.body, "First visitor question?"
    assert_not_includes first.response.body, "beta thought"
    assert_not_includes first.response.body, "Second visitor question?"

    assert_includes second.response.body, "beta thought"
    assert_includes second.response.body, "Second visitor question?"
    assert_not_includes second.response.body, "alpha thought"
    assert_not_includes second.response.body, "First visitor question?"

    first_ids = Message.where(content: ["alpha thought", "First visitor question?"]).distinct.pluck(:session_id)
    second_ids = Message.where(content: ["beta thought", "Second visitor question?"]).distinct.pluck(:session_id)
    assert_equal 1, first_ids.size
    assert_equal 1, second_ids.size
    assert_not_equal first_ids, second_ids
  end

  private

  def start_game(reply)
    stub_openrouter(reply)
    post start_messages_url
  end
end
