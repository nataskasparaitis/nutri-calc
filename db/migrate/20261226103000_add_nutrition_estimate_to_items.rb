class AddNutritionEstimateToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :nutrition_estimate, :json
  end
end
