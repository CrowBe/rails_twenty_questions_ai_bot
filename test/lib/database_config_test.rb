require "test_helper"

class DatabaseConfigTest < ActiveSupport::TestCase
  test "database.yml uses SQLite and has no password" do
    raw = File.read(Rails.root.join("config/database.yml"))
    assert_match(/adapter:\s*sqlite3/, raw)
    assert_no_match(/password:/, raw)
    assert_match(/DATABASE_PATH/, raw)
  end

  test "production database path defaults under storage" do
    config = Rails.application.config.database_configuration
    assert_equal "sqlite3", config.dig("production", "adapter")
    assert_match(%r{\Astorage/}, config.dig("production", "database"))
  end
end
