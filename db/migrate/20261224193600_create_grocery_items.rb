# frozen_string_literal: true

class CreateGroceryItems < ActiveRecord::Migration[8.1]
  def change
    create_table :grocery_items do |t|
      t.references :grocery_list, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.boolean :purchased, null: false, default: false
      t.timestamps
    end
  end
end
