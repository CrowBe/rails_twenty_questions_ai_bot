require "test_helper"

class ChatServiceTest < ActiveSupport::TestCase
  setup do
    @previous_key = ENV["OPENROUTER_API_KEY"]
    @previous_model = ENV["OPENROUTER_MODEL"]
    ENV["OPENROUTER_API_KEY"] = "test-openrouter-key"
    ENV.delete("OPENROUTER_MODEL")
  end

  teardown do
    restore_env("OPENROUTER_API_KEY", @previous_key)
    restore_env("OPENROUTER_MODEL", @previous_model)
  end

  test "posts chat history to OpenRouter and returns the assistant message" do
    captured = nil
    http = fake_http do |request|
      captured = request
      success_response("Does it fit in a pocket?")
    end

    service = ChatService.new(initial_prompt: "Play 20 questions", http: http)
    reply = service.call(chat_history: [{ role: "user", content: "ready" }])

    assert_equal "Does it fit in a pocket?", reply
    assert_equal "https://openrouter.ai/api/v1/chat/completions", captured.uri.to_s
    assert_equal "Bearer test-openrouter-key", captured["Authorization"]
    body = JSON.parse(captured.body)
    assert_equal "google/gemma-4-26b-a4b-it:free", body["model"]
    assert_equal [{ "role" => "user", "content" => "ready" }], body["messages"]
  end

  test "uses OPENROUTER_MODEL when it is a :free model" do
    ENV["OPENROUTER_MODEL"] = "google/gemma-4-31b-it:free"
    captured = nil
    http = fake_http do |request|
      captured = request
      success_response("Is it alive?")
    end

    ChatService.new(initial_prompt: "Play 20 questions", http: http)
      .call(chat_history: [{ role: "user", content: "ready" }])

    assert_equal "google/gemma-4-31b-it:free", JSON.parse(captured.body)["model"]
  end

  test "refuses a model that is not marked :free" do
    ENV["OPENROUTER_MODEL"] = "openai/gpt-4o"
    http = fake_http { flunk "HTTP should not be called for a paid model" }

    error = assert_raises(ChatService::Error) do
      ChatService.new(initial_prompt: "Play 20 questions", http: http)
        .call(chat_history: [{ role: "user", content: "ready" }])
    end
    assert_match(/:free/, error.message)
  end

  test "refuses to call OpenRouter without OPENROUTER_API_KEY" do
    ENV.delete("OPENROUTER_API_KEY")
    http = fake_http { flunk "HTTP should not be called without a key" }

    error = assert_raises(ChatService::Error) do
      ChatService.new(initial_prompt: "Play 20 questions", http: http)
        .call(chat_history: [{ role: "user", content: "ready" }])
    end
    assert_match(/OPENROUTER_API_KEY/, error.message)
  end

  test "exposes the system prompt in chat format" do
    service = ChatService.new(initial_prompt: "Play 20 questions")
    assert_equal({ role: "system", content: "Play 20 questions" }, service.system_prompt)
  end

  private

  def fake_http(&block)
    test = self
    client = Object.new
    client.define_singleton_method(:request) do |request|
      test.instance_exec(request, &block)
    end
    client
  end

  def success_response(content)
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.instance_variable_set(:@body, {
      "choices" => [{ "message" => { "content" => content } }]
    }.to_json)
    response.instance_variable_set(:@read, true)
    response
  end

  def restore_env(name, value)
    if value.nil?
      ENV.delete(name)
    else
      ENV[name] = value
    end
  end
end
