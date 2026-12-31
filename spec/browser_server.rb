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
recipes = Recipe.where(user: users)
RecipeItem.where(recipe: recipes).delete_all
recipes.delete_all
# List deletion cascades to grocery lines, which can still reference catalog foods.
GroceryList.where(user: users).delete_all
Item.where(creator: users).delete_all
users.delete_all

admin = User.create!(admin: true, nickname: "BrowserAdmin", email: "admin@browser.example.test",
                     password: ENV.fetch("BROWSER_PASSWORD"))
bread = admin.created_items.create!(name: "Ruginė duona 100%_LT", serving_name: "Slice", serving_grams: 40,
                                    calories_per_100g: 220, carbohydrate_per_100g: 0, fat_per_100g: 1,
                                    protein_per_100g: 10)
admin.created_items.create!(name: "Avižiniai dribsniai", calories_per_100g: 350, package_weight_grams: 750)
admin.created_items.create!(name: "Šokoladas " + "ž" * 170, image_url: "https://images.invalid/missing")
100.times do |index|
  admin.created_items.create!(name: format("Test food %03d", index), calories_per_100g: 90)
end
125.times do
  admin.food_log_entries.create!(item: bread, grams: 100, meal: "lunch", eaten_on: Date.new(2025, 3, 30))
end

# A reformulation changes fat. Salt from the new panel can only fill the
# compatible April entry. The March entries must keep their incomplete label.
bread.update!(fat_per_100g: 2)
admin.food_log_entries.create!(item: bread, grams: 150, meal: "lunch", eaten_on: Date.new(2025, 4, 2))
bread.update!(salt_per_100g: 0.3)

ingredients = 4.times.map do |index|
  admin.created_items.create!(name: "ZZZ ingredient #{index}", calories_per_100g: 80,
                              image_url: "https://images.invalid/photos/#{index}.svg")
end
%w[desktop phone mobile-webkit].each do |project|
  recipe = admin.recipes.create!(name: "Apkepas #{project}")
  ingredients.each_with_index do |item, index|
    recipe.recipe_items.create!(item: item, grams: (4 - index) * 10)
  end
  admin.food_log_entries.create!(recipe: recipe, meal: "breakfast", eaten_on: Date.new(2025, 4, 10), grams: 50)
end

server = Puma::Server.new(Rails.application)
server.add_tcp_listener("127.0.0.1", 3101)
server.run.join
