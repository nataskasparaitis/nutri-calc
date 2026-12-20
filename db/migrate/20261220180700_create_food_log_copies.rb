# frozen_string_literal: true

class CreateFoodLogCopies < ActiveRecord::Migration[8.1]
  def change
    create_table :food_log_copies, charset: "utf8mb4", collation: "utf8mb4_bin" do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :request_key, limit: 100, null: false
      t.string :operation, null: false
      t.json :entry_ids, null: false
      t.timestamps
      t.index [ :user_id, :request_key ], unique: true
    end
  end
end
