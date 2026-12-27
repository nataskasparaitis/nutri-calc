class SupportLiquidIngredients < ActiveRecord::Migration[8.1]
  def up
    add_column :recipe_items, :millilitres, :decimal, precision: 7, scale: 2
    change_column_null :recipe_items, :grams, true
    add_check_constraint :recipe_items, "(grams IS NULL) <> (millilitres IS NULL)", name: "one_ingredient_measure"
    add_column :food_log_entries, :batch_fraction, :decimal, precision: 3, scale: 2
    remove_check_constraint :food_log_entries, name: "one_portion_measure"
    add_check_constraint :food_log_entries,
      "(grams IS NOT NULL) + (millilitres IS NOT NULL) + (batch_fraction IS NOT NULL) = 1 AND " \
      "(batch_fraction IS NULL OR (recipe_id IS NOT NULL AND batch_fraction > 0 AND batch_fraction <= 1))",
      name: "one_portion_measure"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Convert volume ingredients and batch portions to measured grams first"
  end
end
