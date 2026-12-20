# frozen_string_literal: true

class FreezeFoodLogNutrition < ActiveRecord::Migration[8.1]
  FIELDS = %w[calories fat carbohydrate fiber protein salt].freeze

  def up
    add_column :food_log_entries, :nutrition_snapshot, :json

    # Legacy entries have no historical labels. Freeze the values available at migration time.
    item_totals = FIELDS.map { |key| "'#{key}', CAST(i.#{key}_per_100g AS CHAR)" }.join(", ")
    recipe_totals = FIELDS.map do |key|
      "'#{key}', CAST(COALESCE(SUM(i.#{key}_per_100g * ri.grams * 0.01), 0) AS CHAR)"
    end.join(", ")

    execute <<~SQL
      UPDATE food_log_entries e
      JOIN items i ON i.id = e.item_id
      SET e.nutrition_snapshot = JSON_OBJECT('weight', '100', 'totals', JSON_OBJECT(#{item_totals}))
    SQL
    execute <<~SQL
      UPDATE food_log_entries e
      JOIN (
        SELECT r.id, COALESCE(r.cooked_weight_grams, SUM(ri.grams), 0) AS weight,
               JSON_OBJECT(#{recipe_totals}) AS totals
        FROM recipes r
        LEFT JOIN recipe_items ri ON ri.recipe_id = r.id
        LEFT JOIN items i ON i.id = ri.item_id
        GROUP BY r.id, r.cooked_weight_grams
      ) basis ON basis.id = e.recipe_id
      SET e.nutrition_snapshot = JSON_OBJECT('weight', CAST(basis.weight AS CHAR), 'totals', basis.totals)
    SQL
    change_column_null :food_log_entries, :nutrition_snapshot, false
  end

  def down
    remove_column :food_log_entries, :nutrition_snapshot
  end
end
