class AddAdditionalServingsToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :additional_servings, :json
  end
end
