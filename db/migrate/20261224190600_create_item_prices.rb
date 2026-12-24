# frozen_string_literal: true

class CreateItemPrices < ActiveRecord::Migration[8.1]
  def change
    create_table :item_prices do |t|
      t.references :store_item, null: false, foreign_key: { on_delete: :cascade }
      t.integer :price_cents
      t.integer :discount_price_cents
      t.integer :advertised_price_cents
      t.boolean :available, default: true, null: false
      t.datetime :checked_at, null: false
      t.datetime :valid_from
      t.datetime :valid_until
      t.string :loyalty
      t.string :coupon
      t.integer :buy
      t.integer :pay
      t.integer :limit_packs
      t.index [ :store_item_id, :checked_at ], unique: true
    end
  end
end
