# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

admin_password = ENV["ADMIN_PASSWORD"]
raise "ADMIN_PASSWORD must be set to seed the login user" if admin_password.blank?

user = User.find_or_initialize_by(name: "Ben & Niki")
user.password = admin_password
user.password_confirmation = admin_password
user.save!
