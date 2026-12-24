# frozen_string_literal: true

class GroceryList < ApplicationRecord
  belongs_to :user

  normalizes :name, with: ->(name) { Sanitize::Text.for(name) }
  validates :name, presence: true, length: { maximum: 120 }

  scope :accessible, ->(user) { where(user: user) }
end
