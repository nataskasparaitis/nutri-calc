class CreateDiaryNutritionGaps < ActiveRecord::Migration[8.1]
  def change
    create_table :diary_nutrition_gaps, primary_key: %i[item_id food_log_entry_id] do |t|
      t.bigint :item_id, null: false
      t.references :food_log_entry, null: false, foreign_key: { on_delete: :cascade }
    end
  end
end
