# frozen_string_literal: true

class CreateGroceryMembers < ActiveRecord::Migration[8.1]
  def change
    create_table :grocery_members do |t|
      t.references :grocery_list, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.index [ :grocery_list_id, :user_id ], unique: true
      t.timestamps
    end
  end
end
