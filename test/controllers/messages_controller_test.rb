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
    assert_equal 1, user_message.session_id
    assert_equal "assistant", assistant_message.role
    assert_equal "Is it bigger than a breadbox?", assistant_message.content
    assert_equal 1, assistant_message.session_id
  end

  test "clears chat history" do
    sign_in
    assert Message.count.positive?

    delete destroy_messages_url

    assert_redirected_to messages_url
    assert_equal 0, Message.count
  end
end
