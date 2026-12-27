# frozen_string_literal: true

class GroceryMember < ApplicationRecord
  belongs_to :user
  belongs_to :grocery_list

  scope :accepted, -> { where.not(accepted_at: nil) }
  scope :pending, -> { where(accepted_at: nil) }

  validates :user_id, uniqueness: { scope: :grocery_list_id }
  validate :not_owner

  private

  def not_owner
    errors.add(:user, :invalid) if user_id == grocery_list.user_id
  end
end
