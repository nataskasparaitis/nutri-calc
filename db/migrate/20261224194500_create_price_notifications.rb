# frozen_string_literal: true

class CreatePriceNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :watch_states do |t|
      t.references :price_watch, null: false, foreign_key: { on_delete: :cascade }
      t.references :store_item, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :checked_at, null: false
      t.boolean :qualified, null: false
      t.index [ :price_watch_id, :store_item_id ], unique: true
    end

    create_table :price_notifications do |t|
      t.references :price_watch, null: false, foreign_key: { on_delete: :cascade }
      t.json :offer, null: false
      t.datetime :read_at
      t.timestamps
    end
  end
end
