require "test_helper"

class ChatServiceTest < ActiveSupport::TestCase
  test "returns the assistant message from the API client" do
    fake_client = Object.new
    fake_client.define_singleton_method(:chat) do |parameters:|
      {
        "choices" => [
          { "message" => { "content" => "Does it fit in a pocket?" } }
        ]
      }
    end

    service = ChatService.new(initial_prompt: "Play 20 questions")
    service.define_singleton_method(:client) { fake_client }
    reply = service.call(chat_history: [{ role: "user", content: "ready" }])
    assert_equal "Does it fit in a pocket?", reply
  end

  test "exposes the system prompt in chat format" do
    service = ChatService.new(initial_prompt: "Play 20 questions")
    assert_equal({ role: "system", content: "Play 20 questions" }, service.system_prompt)
  end
end
