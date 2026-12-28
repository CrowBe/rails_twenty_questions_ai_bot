require "test_helper"

class UserSessionsControllerTest < ActionDispatch::IntegrationTest
  test "renders the login page" do
    get root_url
    assert_response :success
    assert_select "title", text: "20 Questions"
    assert_select "h1", text: "20 Questions"
    assert_select "label", text: "Username"
    assert_select "label", text: "Password"
    assert_select "input[type=password]"
    assert_select "button", text: "Show"
  end

  test "signs in with valid credentials" do
    post user_sessions_url, params: { user: { name: users(:player).name, password: "password" } }
    assert_redirected_to messages_path
    follow_redirect!
    assert_response :success
  end

  test "rejects invalid credentials" do
    post user_sessions_url, params: { user: { name: users(:player).name, password: "wrong" } }
    assert_redirected_to root_path
    follow_redirect!
    assert_select "h1", text: "20 Questions"
    assert_select "[role=alert]", text: "Login failed"
  end

  test "logs out a signed-in player" do
    sign_in
    delete logout_url
    assert_redirected_to root_url
    get messages_url
    assert_redirected_to root_url
  end
end
