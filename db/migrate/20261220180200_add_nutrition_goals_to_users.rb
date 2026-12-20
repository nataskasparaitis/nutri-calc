# frozen_string_literal: true

class AddNutritionGoalsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :nutrition_goals, :json
  end
end
