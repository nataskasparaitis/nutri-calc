# frozen_string_literal: true

class SnapshotObservedPackages < ActiveRecord::Migration[8.1]
  def change
    add_column :item_prices, :package, :json
  end
end
