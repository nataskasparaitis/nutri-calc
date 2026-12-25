class CreateCatalogSnapshots < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_snapshots do |t|
      t.references :item, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :store_item, null: false, foreign_key: { on_delete: :cascade }
      t.json :recorded, null: false
      t.timestamps
    end
  end
end
