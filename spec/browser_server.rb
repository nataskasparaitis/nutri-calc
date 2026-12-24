# frozen_string_literal: true

require_relative "../config/environment"
require "puma"

abort "Use only the dedicated local browser test database" unless Rails.env.test? &&
  ENV["BROWSER_TEST"] == "1" && %w[localhost 127.0.0.1].include?(ENV["DB_HOST"]) &&
  ActiveRecord::Base.connection_db_config.database == "nutri_calc_browser_test"

# Recreate just this suite's synthetic accounts and their records on every run.
users = User.where("email LIKE ?", "%@browser.example.test")
Session.where(user: users).delete_all
FoodLogEntry.where(user: users).delete_all
Item.where(creator: users).delete_all
users.delete_all

admin = User.create!(admin: true, nickname: "BrowserAdmin", email: "admin@browser.example.test",
                     password: ENV.fetch("BROWSER_PASSWORD"))
bread = admin.created_items.create!(name: "Ruginė duona 100%_LT", serving_name: "Slice", serving_grams: 40,
                                    calories_per_100g: 220, carbohydrate_per_100g: 0, fat_per_100g: 2,
                                    protein_per_100g: 10, salt_per_100g: 0.3)
admin.created_items.create!(name: "Avižiniai dribsniai", calories_per_100g: 350)
admin.created_items.create!(name: "Šokoladas " + "ž" * 170, image_url: "https://images.invalid/missing")
100.times do |index|
  admin.created_items.create!(name: format("Test food %03d", index), calories_per_100g: 90)
end
125.times do
  admin.food_log_entries.create!(item: bread, grams: 100, meal: "lunch", eaten_on: Date.new(2025, 3, 30))
end

server = Puma::Server.new(Rails.application)
server.add_tcp_listener("127.0.0.1", 3101)
server.run.join
