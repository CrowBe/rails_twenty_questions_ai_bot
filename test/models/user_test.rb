require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "authenticates with the correct password" do
    user = users(:player)
    assert user.authenticate("password")
    assert_not user.authenticate("wrong")
  end

  test "requires a unique name" do
    duplicate = User.new(name: users(:player).name, password: "password", password_confirmation: "password")
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:name], "has already been taken"
  end
end
