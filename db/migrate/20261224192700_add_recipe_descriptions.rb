# frozen_string_literal: true

class AddRecipeDescriptions < ActiveRecord::Migration[8.1]
  def change
    add_column :recipes, :description, :text
  end
end
