require "test_helper"

class UserSessionsControllerTest < ActionDispatch::IntegrationTest
  test "renders the login page" do
    get root_url
    assert_response :success
    assert_select "h1", text: "Login page"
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
    assert_select "h1", text: "Login page"
  end
end
