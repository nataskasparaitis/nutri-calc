# frozen_string_literal: true

class AddShoppingQuantities < ActiveRecord::Migration[8.1]
  def change
    change_table :grocery_items, bulk: true do |t|
      t.references :item, foreign_key: true
      t.references :alternative_group, foreign_key: { on_delete: :nullify }
      t.decimal :quantity, precision: 9, scale: 2
      t.string :unit
    end
  end
end
