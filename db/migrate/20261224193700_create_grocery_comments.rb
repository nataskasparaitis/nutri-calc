# frozen_string_literal: true

class CreateGroceryComments < ActiveRecord::Migration[8.1]
  def change
    create_table :grocery_comments do |t|
      t.references :grocery_item, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.text :body, null: false
      t.timestamps
    end
  end
end
