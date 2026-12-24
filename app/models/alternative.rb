# frozen_string_literal: true

class Alternative < ApplicationRecord
  belongs_to :item
  belongs_to :alternative_group

  validates :item_id, uniqueness: { scope: :alternative_group_id }
  validates :brand, :review, presence: true, length: { maximum: 255 }
  validate :comparable

  private

  def comparable
    field = AlternativeGroup::UNITS.fetch(alternative_group.unit)
    errors.add(:item, "incompatible package unit") unless item.public_send(field)
  end
end
