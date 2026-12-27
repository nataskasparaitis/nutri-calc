# frozen_string_literal: true

class TrackPhotoIndexing < ActiveRecord::Migration[8.1]
  def change
    create_table :photo_index_runs do |t|
      t.string :state, null: false, default: "completed"
      t.string :lease
      t.boolean :retrying, null: false, default: false
      t.json :stores, null: false
      t.integer :unsupported, null: false, default: 0
      t.timestamps
    end

    create_table :photo_index_failures do |t|
      t.string :url_key, limit: 64, null: false, index: { unique: true }
      t.string :source, null: false
    end
  end
end
