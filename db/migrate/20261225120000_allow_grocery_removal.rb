class AllowGroceryRemoval < ActiveRecord::Migration[8.1]
  def change
    add_column :grocery_items, :removed_at, :datetime
    add_index :grocery_items, :removed_at
  end
end
