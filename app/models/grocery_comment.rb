# frozen_string_literal: true

class GroceryComment < ApplicationRecord
  belongs_to :grocery_item
  belongs_to :user

  normalizes :body, with: ->(body) { body.strip }
  validates :body, presence: true, length: { maximum: 2000 }

  def details
    { id: id, body: body, nickname: user.nickname, created_at: created_at }
  end
end
