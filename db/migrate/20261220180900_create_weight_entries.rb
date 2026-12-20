# frozen_string_literal: true

class CreateWeightEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :weight_entries, charset: "utf8mb4", collation: "utf8mb4_unicode_ci" do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :measured_on, null: false
      t.decimal :kilograms, precision: 7, scale: 2, null: false
      t.timestamps
      t.index [ :user_id, :measured_on ], unique: true
    end
  end
end
