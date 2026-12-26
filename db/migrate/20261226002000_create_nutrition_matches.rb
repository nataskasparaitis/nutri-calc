class CreateNutritionMatches < ActiveRecord::Migration[8.1]
  def change
    create_table :nutrition_matches do |t|
      t.references :item, null: false, foreign_key: { on_delete: :cascade }
      t.references :reviewer, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :fingerprint, limit: 64, null: false
      t.string :state, null: false
      t.string :reason, null: false
      t.string :source, null: false
      t.text :source_name, null: false
      t.text :source_url, null: false
      t.json :baseline, null: false
      t.json :proposed, null: false
      t.timestamps
      t.index :fingerprint, unique: true
      t.index [ :state, :id ]
    end
  end
end
