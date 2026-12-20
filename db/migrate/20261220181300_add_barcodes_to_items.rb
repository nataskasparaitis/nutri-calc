# frozen_string_literal: true

class AddBarcodesToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :barcode, :string, limit: 14
    add_column :items, :gtin, :virtual, type: :string, limit: 14, as: "lpad(barcode,14,'0')"
    add_index :items, [ :gtin, :active ], unique: true, name: "idx_gtin_active"
  end
end
