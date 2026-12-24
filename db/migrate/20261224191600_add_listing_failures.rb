# frozen_string_literal: true

class AddListingFailures < ActiveRecord::Migration[8.1]
  def change
    add_column :store_items, :failed_at, :datetime
    add_column :store_items, :failure, :string
  end
end
