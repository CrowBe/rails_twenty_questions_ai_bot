require "application_system_test_case"

class MessagesTest < ApplicationSystemTestCase
  test "a signed-in player can open the game" do
    visit root_url
    fill_in "Username", with: users(:player).name
    fill_in "Password", with: "password"
    click_on "Let's Play!"

    assert_selector "h1", text: "20 Questions"
    assert_selector "a", text: "New Game"
    assert_selector "button", text: "I'm ready, start!"
    assert_text "Question 0 / 20"
  end
end
