require "test_helper"

class DatabaseConfigTest < ActiveSupport::TestCase
  test "database.yml does not contain a literal password" do
    raw = File.read(Rails.root.join("config/database.yml"))
    password_lines = raw.lines.grep(/^\s*password:/)
    assert password_lines.any?, "expected database.yml to declare password from the environment"
    password_lines.each do |line|
      assert_match(/ENV/, line, "database.yml password must come from the environment")
    end
  end
end
