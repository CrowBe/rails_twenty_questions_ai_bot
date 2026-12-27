require "test_helper"

class MessageTest < ActiveSupport::TestCase
  test "requires content, role, and session_id" do
    message = Message.new
    assert_not message.valid?
    assert_includes message.errors[:content], "can't be blank"
    assert_includes message.errors[:role], "can't be blank"
    assert_includes message.errors[:session_id], "can't be blank"
  end

  test "accepts a complete message" do
    message = Message.new(content: "Ready", role: "user", session_id: "browser-session")
    assert message.valid?
  end
end
