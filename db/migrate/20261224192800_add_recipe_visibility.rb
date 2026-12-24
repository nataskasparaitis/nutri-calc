# frozen_string_literal: true

class AddRecipeVisibility < ActiveRecord::Migration[8.1]
  def change
    add_column :recipes, :visibility, :string, limit: 7, default: "private", null: false
    add_index :recipes, [ :visibility, :deleted_at, :id ]
  end
end
