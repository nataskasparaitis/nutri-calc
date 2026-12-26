class AddRecipeCategories < ActiveRecord::Migration[8.1]
  def change
    add_column :recipes, :category, :string, limit: 32
    add_index :recipes, [ :category, :visibility, :deleted_at ]
  end
end
