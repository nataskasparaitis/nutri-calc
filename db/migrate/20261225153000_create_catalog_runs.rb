class CreateCatalogRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_runs do |t|
      t.references :store, null: false, foreign_key: true
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :operation, null: false
      t.boolean :dry_run, default: true, null: false
      t.string :state, null: false, default: "queued"
      t.string :lease
      t.string :failure
      t.boolean :discovered, null: false, default: false
      t.integer :elapsed_ms, null: false, default: 0
      t.timestamps
      t.index [ :store_id, :state ]
    end

    create_table :catalog_entries do |t|
      t.references :catalog_run, null: false, foreign_key: true
      t.string :external_id, null: false, limit: 150
      t.json :payload, null: false
      t.string :outcome, null: false, default: "pending"
      t.timestamps
      t.index [ :catalog_run_id, :external_id ], unique: true
      t.index [ :catalog_run_id, :outcome, :id ]
    end
  end
end
