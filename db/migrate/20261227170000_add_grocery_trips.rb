class AddGroceryTrips < ActiveRecord::Migration[8.1]
  def change
    create_table :grocery_trips do |t|
      t.references :grocery_list, null: false, foreign_key: { on_delete: :cascade }
      t.references :buyer, foreign_key: { to_table: :users, on_delete: :nullify }
      t.integer :item_count, null: false
      t.timestamps
      t.index [ :grocery_list_id, :id ]
    end

    add_reference :grocery_items, :checked_by, foreign_key: { to_table: :users, on_delete: :nullify }
    add_reference :grocery_items, :grocery_trip, foreign_key: { on_delete: :cascade }
    add_index :grocery_items, [ :grocery_list_id, :grocery_trip_id, :checked_by_id ], name: "index_groceries_for_checkout"
  end
end
