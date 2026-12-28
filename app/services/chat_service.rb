require "json"
require "net/http"
require "openssl"
require "uri"

class ChatService
  DEFAULT_MODEL = "google/gemma-4-26b-a4b-it:free"
  ENDPOINT = URI("https://openrouter.ai/api/v1/chat/completions")
  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 30

  class Error < StandardError; end

  attr_reader :message

  def initialize(initial_prompt:)
    @initial_prompt = initial_prompt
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

    response = perform_request(request)
    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.error("OpenRouter request failed with HTTP #{response.code}")
      raise Error, "OpenRouter request failed with HTTP #{response.code}"
    end

    payload = JSON.parse(response.body)
    content = payload.dig("choices", 0, "message", "content")
    raise Error, "OpenRouter response did not include an assistant message" if content.blank?

    content
  rescue JSON::ParserError
    Rails.logger.error("OpenRouter response was not valid JSON")
    raise Error, "OpenRouter response was not valid JSON"
  end

  private

  def perform_request(request)
    Net::HTTP.start(
      ENDPOINT.hostname,
      ENDPOINT.port,
      use_ssl: true,
      open_timeout: OPEN_TIMEOUT,
      read_timeout: READ_TIMEOUT
    ) do |http|
      http.request(request)
    end
  rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, IOError => error
    Rails.logger.error("OpenRouter network error: #{error.class}")
    raise Error, "OpenRouter request failed"
  end
end
