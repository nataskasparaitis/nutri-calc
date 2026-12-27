class AddNutritionSourceToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :nutrition_source, :json
  end
end
