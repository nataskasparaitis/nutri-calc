# frozen_string_literal: true

class GroceryList < ApplicationRecord
  belongs_to :user
  has_many :grocery_members
  has_many :grocery_trips
  has_many :grocery_items, -> { where(removed_at: nil, grocery_trip_id: nil) }

  normalizes :name, with: ->(name) { Sanitize::Text.for(name) }
  validates :name, presence: true, length: { maximum: 120 }

  scope :accessible, ->(user) { where(user: user).or(where(id: GroceryMember.accepted.where(user: user).select(:grocery_list_id))) }

  # Item and comment writes touch the list. Lock it first so concurrent shoppers
  # never have to upgrade competing foreign key locks when finishing their trips.
  def with_shopper_lock(shopper)
    with_lock do
      grocery_members.accepted.lock.find_by!(user: shopper) unless user_id == shopper.id
      yield
    end
  end
end
