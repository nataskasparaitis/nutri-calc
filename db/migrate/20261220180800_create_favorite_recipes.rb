# frozen_string_literal: true

class CreateFavoriteRecipes < ActiveRecord::Migration[8.1]
  def change
    create_table :favorite_recipes, charset: "utf8mb4", collation: "utf8mb4_unicode_ci" do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :recipe, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
      t.index [ :user_id, :recipe_id ], unique: true
    end
  end
end
