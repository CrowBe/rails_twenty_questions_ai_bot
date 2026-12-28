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

  test "renders the game for a signed-in player" do
    sign_in
    get messages_url
    assert_response :success
    assert_select "title", text: "20 Questions"
    assert_select "meta[name=viewport][content=?]", "width=device-width, initial-scale=1, viewport-fit=cover, interactive-widget=resizes-content"
    assert_select "html[data-theme=retro]"
    assert_select "h1", text: /20 Questions/
    assert_select "a", text: "New Game"
    assert_select "button", text: "Log out"
    assert_select ".chat.chat-start"
    assert_no_match(/Message was successfully created/, response.body)
    assert_no_match(/female-icon-niki/, response.body)
  end

  test "redirects to the plain messages page after posting a question" do
    sign_in
    stub_openrouter("Is it bigger than a breadbox?")

    post messages_url, params: { message: { content: "yes" } }

    assert_response :redirect
    assert_equal "http://www.example.com/messages", response.location
    assert_equal "/messages", URI.parse(response.location).path
    assert_no_match(/ActiveRecord/, response.location)
  end

  test "posts a question to OpenRouter and saves the parsed reply" do
    sign_in
    stub_openrouter("Is it bigger than a breadbox?")

    assert_difference("Message.count", 2) do
      post messages_url, params: { message: { content: "yes" } }
    end

    assert_response :redirect
    assert_equal messages_url, response.location
    assert_equal "/messages", URI.parse(response.location).path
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

    assert_requested :post, OPENROUTER_CHAT_URL do |request|
      body = JSON.parse(request.body)
      request.headers["Authorization"].to_s.start_with?("Bearer ") &&
        request.headers["Content-Type"].to_s.include?("application/json") &&
        body["model"] == "google/gemma-4-26b-a4b-it:free" &&
        body["messages"].is_a?(Array) &&
        body["messages"].any? { |message| message["role"] == "user" && message["content"] == "yes" }
    end
  end

  test "shows a friendly error when OpenRouter returns 5xx" do
    sign_in
    stub_openrouter("upstream failed", status: 502)

    log = capture_rails_log do
      assert_no_difference("Message.count") do
        post messages_url, params: { message: { content: "yes" } }
      end
    end

    assert_redirected_to messages_url
    follow_redirect!
    assert_response :success
    assert_select "[role=alert]", text: "Sorry, I couldn't get a reply just now. Please try again."
    assert_match(/Chat request failed/, log)
    assert_no_match(/#{Regexp.escape(ENV.fetch("OPENROUTER_API_KEY"))}/, log)
    assert_no_match(/Authorization/i, log)
  end

  test "shows a friendly error when the OpenRouter request times out" do
    sign_in
    stub_openrouter_timeout

    log = capture_rails_log do
      assert_no_difference("Message.count") do
        post messages_url, params: { message: { content: "yes" } }
      end
    end

    assert_redirected_to messages_url
    follow_redirect!
    assert_response :success
    assert_select "[role=alert]", text: "Sorry, I couldn't get a reply just now. Please try again."
    assert_match(/Chat request failed/, log)
    assert_no_match(/#{Regexp.escape(ENV.fetch("OPENROUTER_API_KEY"))}/, log)
    assert_no_match(/Authorization/i, log)
  end

  test "clears only the current browser session chat history" do
    sign_in
    stub_openrouter("Is it alive?")
    post messages_url, params: { message: { content: "ready" } }
    current_session_id = Message.order(:created_at).last.session_id
    assert Message.where(session_id: current_session_id).exists?
    fixture_count = Message.where(session_id: "1").count
    assert fixture_count.positive?

    delete destroy_messages_url

    assert_redirected_to messages_url
    assert_equal 0, Message.where(session_id: current_session_id).count
    assert_equal fixture_count, Message.where(session_id: "1").count
  end

  test "each browser session keeps its own game" do
    first = open_session
    second = open_session

    [first, second].each do |browser|
      browser.post user_sessions_path, params: { user: { name: users(:player).name, password: "password" } }
    end

    stub_request(:post, OPENROUTER_CHAT_URL).to_return do |request|
      last_user_message = JSON.parse(request.body)["messages"].reverse.find { |message| message["role"] == "user" }
      reply = last_user_message["content"].include?("alpha") ? "First visitor question?" : "Second visitor question?"
      {
        status: 200,
        body: { "choices" => [{ "message" => { "content" => reply } }] }.to_json,
        headers: { "Content-Type" => "application/json" }
      }
    end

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
end
