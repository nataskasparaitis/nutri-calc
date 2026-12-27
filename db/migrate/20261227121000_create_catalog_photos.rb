# frozen_string_literal: true

class CreateCatalogPhotos < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_photos do |t|
      t.string :url_key, limit: 64, null: false, index: { unique: true }
      t.binary :fingerprint, null: false
      t.timestamps
    end
  end
end
