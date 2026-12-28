ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "webmock/minitest"

WebMock.disable_net_connect!(allow_localhost: true)

ENV["OPENROUTER_API_KEY"] ||= "test-openrouter-key"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    OPENROUTER_CHAT_URL = "https://openrouter.ai/api/v1/chat/completions"

    def stub_openrouter(reply = "Is it a person?", status: 200)
      body = if status == 200
        { "choices" => [{ "message" => { "content" => reply } }] }.to_json
      else
        reply
      end

      stub_request(:post, OPENROUTER_CHAT_URL).to_return(
        status: status,
        body: body,
        headers: { "Content-Type" => "application/json" }
      )
    end

    def stub_openrouter_timeout
      stub_request(:post, OPENROUTER_CHAT_URL).to_timeout
    end

    def capture_rails_log
      io = StringIO.new
      original_logger = Rails.logger
      Rails.logger = ActiveSupport::Logger.new(io)
      yield
      io.string
    ensure
      Rails.logger = original_logger
    end
  end
end

class ActionDispatch::IntegrationTest
  def sign_in(user = users(:player), password: "password")
    post user_sessions_path, params: { user: { name: user.name, password: password } }
  end
end
