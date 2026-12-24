# frozen_string_literal: true

class CreateAlternativeGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :alternative_groups do |t|
      t.string :name, null: false
      t.string :unit, null: false
      t.index :name, unique: true
    end
    create_table :alternatives do |t|
      t.references :item, null: false, foreign_key: true
      t.references :alternative_group, null: false, foreign_key: { on_delete: :cascade }
      t.string :brand, null: false
      t.string :review, null: false
      t.index [ :alternative_group_id, :item_id ], unique: true
    end
  end
end
