require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  test "seeds the login user from ADMIN_PASSWORD" do
    previous = ENV["ADMIN_PASSWORD"]
    ENV["ADMIN_PASSWORD"] = "seed-password"

    Rails.application.load_seed

    user = User.find_by!(name: "Ben & Niki")
    assert user.authenticate("seed-password")
  ensure
    ENV["ADMIN_PASSWORD"] = previous
  end

  test "refuses to seed without ADMIN_PASSWORD" do
    previous = ENV["ADMIN_PASSWORD"]
    ENV.delete("ADMIN_PASSWORD")

    error = assert_raises(RuntimeError) { Rails.application.load_seed }
    assert_match(/ADMIN_PASSWORD/, error.message)
  ensure
    ENV["ADMIN_PASSWORD"] = previous
  end
end
