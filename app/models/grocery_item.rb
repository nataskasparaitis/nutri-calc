# frozen_string_literal: true

class GroceryItem < ApplicationRecord
  belongs_to :grocery_list
  has_many :grocery_comments

  normalizes :name, with: ->(name) { Sanitize::Text.for(name) }
  validates :name, presence: true, length: { maximum: 191 }
end
