# frozen_string_literal: true

class AddOfferStoreTerms < ActiveRecord::Migration[8.1]
  def change
    add_column :item_prices, :store_terms, :string
  end
end
