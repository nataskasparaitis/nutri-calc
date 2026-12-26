class AddVolumeLabelsAndPortions < ActiveRecord::Migration[8.1]
  def change
    %w[calories fat carbohydrate fiber protein salt].each do |nutrient|
      add_column :items, "#{nutrient}_per_100ml", :decimal, precision: 5, scale: 2
    end
    change_column_null :food_log_entries, :grams, true
    add_column :food_log_entries, :millilitres, :decimal, precision: 7, scale: 2
    add_check_constraint :food_log_entries, "(grams IS NULL) <> (millilitres IS NULL)", name: "one_portion_measure"
  end
end
