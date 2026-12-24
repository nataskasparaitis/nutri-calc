# frozen_string_literal: true

class CreateRetailImports < ActiveRecord::Migration[8.1]
  def change
    add_column :stores, :enabled, :boolean, null: false, default: true
    create_table :retail_imports do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :store, null: false, foreign_key: true
      t.string :url, null: false, limit: 2048
      t.integer :max_products, null: false
      t.string :state, null: false, default: "queued"
      t.boolean :complete, null: false, default: false
      t.timestamps
    end
    create_table :import_rows do |t|
      t.references :retail_import, null: false, foreign_key: { on_delete: :cascade }
      t.string :url, null: false, limit: 2048
      t.string :state, null: false, default: "pending"
      t.json :proposal
      t.json :evidence
      t.timestamps
    end
  end
end
