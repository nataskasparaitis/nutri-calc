# frozen_string_literal: true

class GroceryComment < ApplicationRecord
  belongs_to :grocery_item
  belongs_to :user

  normalizes :body, with: ->(body) { body.strip }
  validates :body, presence: true, length: { maximum: 2000 }

  # Update the shared list without invalidating concurrent edits to the item.
  after_create { grocery_item.grocery_list.touch }

  def self.summaries(ids)
    groups = where(grocery_item_id: ids).group(:grocery_item_id)
      .pluck(:grocery_item_id, Arel.sql("COUNT(*)"), Arel.sql("MAX(id)"))
    bodies = where(id: groups.map(&:last)).pluck(:id, :body).to_h
    groups.to_h do |item_id, count, latest_id|
      [ item_id, { count: count, preview: bodies[latest_id].to_s.squish.truncate(100) } ]
    end
  end

  def details
    { id: id, body: body, nickname: user.nickname, created_at: created_at }
  end
end
