# frozen_string_literal: true

class AddImageUrlToRecipes < ActiveRecord::Migration[8.1]
  def change
    add_column :recipes, :image_url, :string, limit: 2048, collation: "utf8mb4_bin"
  end
end
