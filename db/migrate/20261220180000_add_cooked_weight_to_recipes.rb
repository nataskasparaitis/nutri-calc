# frozen_string_literal: true

class AddCookedWeightToRecipes < ActiveRecord::Migration[8.1]
  def change
    add_column :recipes, :cooked_weight_grams, :decimal, precision: 7, scale: 2
  end
end
