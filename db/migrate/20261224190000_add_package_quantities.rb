# frozen_string_literal: true

class AddPackageQuantities < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :package_weight_grams, :decimal, precision: 9, scale: 2
    add_column :items, :package_volume_ml, :decimal, precision: 9, scale: 2
    add_column :items, :package_count, :integer
  end
end
