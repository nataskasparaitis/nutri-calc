class AddStorePreferencesToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :store_preferences, :json
  end
end
