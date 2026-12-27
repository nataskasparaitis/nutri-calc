# frozen_string_literal: true

class GroceryList < ApplicationRecord
  belongs_to :user
  has_many :grocery_members
  has_many :grocery_trips
  has_many :grocery_items, -> { where(removed_at: nil, grocery_trip_id: nil) }

  normalizes :name, with: ->(name) { Sanitize::Text.for(name) }
  validates :name, presence: true, length: { maximum: 120 }

  scope :accessible, ->(user) { where(user: user).or(where(id: GroceryMember.accepted.where(user: user).select(:grocery_list_id))) }
end
