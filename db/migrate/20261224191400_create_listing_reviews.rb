# frozen_string_literal: true

class CreateListingReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :listing_reviews do |t|
      t.references :store, null: false, foreign_key: true
      t.string :external_id, null: false, limit: 150
      t.references :user, foreign_key: { on_delete: :nullify }
      t.references :item, foreign_key: true
      t.string :decision, null: false
      t.references :import_row, foreign_key: { on_delete: :nullify }
      t.timestamps
      t.index [ :store_id, :external_id, :id ]
    end
  end
end
