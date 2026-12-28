require "json"
require "net/http"
require "uri"

class ChatService
  DEFAULT_MODEL = "google/gemma-4-26b-a4b-it:free"
  ENDPOINT = URI("https://openrouter.ai/api/v1/chat/completions")

  class Error < StandardError; end

  attr_reader :message

  def initialize(initial_prompt:, http: nil)
    @initial_prompt = initial_prompt
    @http = http
  end

  def system_prompt
    { role: "system", content: @initial_prompt }
  end

  def self.model
    model = ENV.fetch("OPENROUTER_MODEL", DEFAULT_MODEL)
    unless model.end_with?(":free")
      raise Error, "OPENROUTER_MODEL must be an OpenRouter :free model"
    end
    model
  end

  # chat_history: {role: "system" | "user" | "assistant", content: string}[]
  def call(chat_history:)
    api_key = ENV["OPENROUTER_API_KEY"]
    raise Error, "OPENROUTER_API_KEY is not set" if api_key.blank?

    request = Net::HTTP::Post.new(ENDPOINT)
    request["Authorization"] = "Bearer #{api_key}"
    request["Content-Type"] = "application/json"
    request["HTTP-Referer"] = "https://github.com/CrowBe/rails_twenty_questions_ai_bot"
    request["X-Title"] = "Twenty Questions"
    request.body = {
      model: self.class.model,
      messages: chat_history,
      temperature: 0.7
    }.to_json

    response = http.request(request)
    unless response.is_a?(Net::HTTPSuccess)
      raise Error, "OpenRouter request failed with HTTP #{response.code}"
    end

    payload = JSON.parse(response.body)
    content = payload.dig("choices", 0, "message", "content")
    raise Error, "OpenRouter response did not include an assistant message" if content.blank?

    content
  end

  private

  def http
    @http || Net::HTTP
  end
end
