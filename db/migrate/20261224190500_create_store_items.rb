# frozen_string_literal: true

class CreateStoreItems < ActiveRecord::Migration[8.1]
  def change
    create_table :store_items do |t|
      t.references :store, null: false, foreign_key: true
      t.references :item, foreign_key: true
      t.string :external_id, null: false, limit: 150
      t.string :original_name, null: false
      t.string :source_url, null: false, limit: 2048
      t.string :barcode, limit: 14
      t.decimal :package_weight_grams, precision: 9, scale: 2
      t.decimal :package_volume_ml, precision: 9, scale: 2
      t.integer :package_count
      t.timestamps
      t.index [ :store_id, :external_id ], unique: true
    end
  end
end
