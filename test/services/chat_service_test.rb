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
    stub_openrouter("Does it fit in a pocket?")

    service = ChatService.new(initial_prompt: "Play 20 questions")
    reply = service.call(chat_history: [{ role: "user", content: "ready" }])

    assert_equal "Does it fit in a pocket?", reply
    assert_requested :post, OPENROUTER_CHAT_URL do |request|
      body = JSON.parse(request.body)
      request.headers["Authorization"].to_s.start_with?("Bearer ") &&
        request.headers["Content-Type"].to_s.include?("application/json") &&
        body["model"] == "google/gemma-4-26b-a4b-it:free" &&
        body["messages"] == [{ "role" => "user", "content" => "ready" }]
    end
  end

  test "uses OPENROUTER_MODEL when it is a :free model" do
    ENV["OPENROUTER_MODEL"] = "google/gemma-4-31b-it:free"
    stub_openrouter("Is it alive?")

    ChatService.new(initial_prompt: "Play 20 questions")
      .call(chat_history: [{ role: "user", content: "ready" }])

    assert_requested :post, OPENROUTER_CHAT_URL do |request|
      JSON.parse(request.body)["model"] == "google/gemma-4-31b-it:free"
    end
  end

  test "refuses a model that is not marked :free" do
    ENV["OPENROUTER_MODEL"] = "openai/gpt-4o"
    stub_openrouter("should not be used")

    error = assert_raises(ChatService::Error) do
      ChatService.new(initial_prompt: "Play 20 questions")
        .call(chat_history: [{ role: "user", content: "ready" }])
    end
    assert_match(/:free/, error.message)
    assert_not_requested :post, OPENROUTER_CHAT_URL
  end

  test "refuses to call OpenRouter without OPENROUTER_API_KEY" do
    ENV.delete("OPENROUTER_API_KEY")
    stub_openrouter("should not be used")

    error = assert_raises(ChatService::Error) do
      ChatService.new(initial_prompt: "Play 20 questions")
        .call(chat_history: [{ role: "user", content: "ready" }])
    end
    assert_match(/OPENROUTER_API_KEY/, error.message)
    assert_not_requested :post, OPENROUTER_CHAT_URL
  end

  test "raises a service error when OpenRouter returns 5xx" do
    stub_openrouter("upstream failed", status: 503)

    log = capture_rails_log do
      error = assert_raises(ChatService::Error) do
        ChatService.new(initial_prompt: "Play 20 questions")
          .call(chat_history: [{ role: "user", content: "ready" }])
      end
      assert_match(/HTTP 503/, error.message)
    end

    assert_match(/OpenRouter request failed with HTTP 503/, log)
    assert_no_match(/#{Regexp.escape(ENV.fetch("OPENROUTER_API_KEY"))}/, log)
    assert_no_match(/Authorization/i, log)
  end

  test "raises a service error when the OpenRouter request times out" do
    stub_openrouter_timeout

    log = capture_rails_log do
      error = assert_raises(ChatService::Error) do
        ChatService.new(initial_prompt: "Play 20 questions")
          .call(chat_history: [{ role: "user", content: "ready" }])
      end
      assert_match(/OpenRouter request failed/, error.message)
    end

    assert_match(/OpenRouter network error/, log)
    assert_no_match(/#{Regexp.escape(ENV.fetch("OPENROUTER_API_KEY"))}/, log)
    assert_no_match(/Authorization/i, log)
  end

  test "exposes the system prompt in chat format" do
    service = ChatService.new(initial_prompt: "Play 20 questions")
    assert_equal({ role: "system", content: "Play 20 questions" }, service.system_prompt)
  end

  private

  def restore_env(name, value)
    if value.nil?
      ENV.delete(name)
    else
      ENV[name] = value
    end
  end
end
