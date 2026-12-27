require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  test "redirects unauthenticated visitors away from the game" do
    get messages_url
    assert_response :unauthorized
  end

  test "rejects unauthenticated message posts" do
    assert_no_difference("Message.count") do
      post messages_url, params: { message: { content: "yes" } }
    end
    assert_response :unauthorized
  end

  test "renders the game for a signed-in player" do
    sign_in
    get messages_url
    assert_response :success
    assert_select "h1", text: /20 Questions/
    assert_select "a", text: "New Chat"
  end

  test "stores the player message and a stubbed assistant reply" do
    sign_in

    stub_chat_service("Is it bigger than a breadbox?") do
      assert_difference("Message.count", 2) do
        post messages_url, params: { message: { content: "yes" } }
      end
    end

    assert_response :redirect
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
  end

  test "clears only the current browser session chat history" do
    sign_in
    stub_chat_service("Is it alive?") do
      post messages_url, params: { message: { content: "ready" } }
    end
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

    stub_chat_service("First visitor question?") do
      first.post messages_url, params: { message: { content: "alpha thought" } }
    end
    stub_chat_service("Second visitor question?") do
      second.post messages_url, params: { message: { content: "beta thought" } }
    end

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
