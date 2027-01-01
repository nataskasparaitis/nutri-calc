class AddRestaurantPortions < ActiveRecord::Migration[8.1]
  def up
    add_column :items, :restaurant, :string, limit: 80
    add_column :items, :menu_url, :string, limit: 512
    add_column :items, :menu_note, :string
    add_index :items, :menu_url, unique: true
    add_index :items, [ :category, :deleted_at, :restaurant ]
    %i[calories protein carbohydrate fat salt].each do |nutrient|
      add_column :items, "#{nutrient}_per_portion", :decimal, precision: 6, scale: 2
    end
    add_column :food_log_entries, :portions, :decimal, precision: 7, scale: 2
    remove_check_constraint :food_log_entries, name: "one_portion_measure"
    add_check_constraint :food_log_entries,
      "(grams IS NOT NULL) + (millilitres IS NOT NULL) + (batch_fraction IS NOT NULL) + (portions IS NOT NULL) = 1 AND " \
      "(batch_fraction IS NULL OR (recipe_id IS NOT NULL AND batch_fraction > 0 AND batch_fraction <= 1)) AND " \
      "(portions IS NULL OR (item_id IS NOT NULL AND portions > 0))", name: "one_portion_measure"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Restaurant portions have no equivalent weight"
  end
end
