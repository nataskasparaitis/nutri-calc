class AddFoodCategories < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :category, :string, limit: 32, null: false, default: "other"
    change_column_default :items, :category, from: "other", to: nil
    add_index :items, [ :category, :deleted_at, :name, :id ]
  end
end
