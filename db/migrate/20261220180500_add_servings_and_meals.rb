# frozen_string_literal: true

class AddServingsAndMeals < ActiveRecord::Migration[8.1]
  def change
    %i[items recipes].each do |table|
      add_column table, :serving_name, :string, limit: 60
      add_column table, :serving_grams, :decimal, precision: 7, scale: 2
    end
    add_column :food_log_entries, :meal, :string, limit: 12
  end
end
