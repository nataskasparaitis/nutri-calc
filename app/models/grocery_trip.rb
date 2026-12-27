# frozen_string_literal: true

class GroceryTrip < ApplicationRecord
  belongs_to :grocery_list, touch: true
  belongs_to :buyer, class_name: "User", optional: true
  has_many :grocery_items

  def summary
    { id: id, buyer: buyer&.nickname, completed_at: created_at, item_count: item_count }
  end

  def lines
    grocery_items.order(:id).select(:id, :name, :unit, :quantity)
  end
end
