class AddServingMillilitresToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :serving_millilitres, :decimal, precision: 7, scale: 2
    add_check_constraint :items, "serving_grams IS NULL OR serving_millilitres IS NULL", name: "one_serving_unit"
  end
end
