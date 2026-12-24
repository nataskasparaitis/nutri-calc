# frozen_string_literal: true

class CreatePriceWatches < ActiveRecord::Migration[8.1]
  def change
    create_table :price_watches do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :item, foreign_key: true
      t.references :alternative_group, foreign_key: { on_delete: :cascade }
      t.references :store, foreign_key: true
      t.string :area, limit: 100
      t.string :unit, null: false
      t.integer :target_cents
      t.string :cards, null: false, default: ""
      t.string :coupons, null: false, default: ""
      t.boolean :paused, null: false, default: false
      t.timestamps
    end
  end
end
