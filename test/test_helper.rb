ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

module ChatServiceStub
  def stub_chat_service(reply = "Is it a person?")
    ChatService.class_eval do
      alias_method :call_without_stub, :call unless method_defined?(:call_without_stub)
      define_method(:call) { |chat_history:| reply }
    end
    yield
  ensure
    ChatService.class_eval do
      if method_defined?(:call_without_stub)
        alias_method :call, :call_without_stub
        remove_method :call_without_stub
      end
    end
  end
end

class ActionDispatch::IntegrationTest
  include ChatServiceStub

  def sign_in(user = users(:player), password: "password")
    post user_sessions_path, params: { user: { name: user.name, password: password } }
  end
end
