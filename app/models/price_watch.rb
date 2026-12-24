# frozen_string_literal: true

class PriceWatch < ApplicationRecord
  belongs_to :user
  belongs_to :item, optional: true
  belongs_to :alternative_group, optional: true
  belongs_to :store, optional: true

  validates :target_cents, numericality: { only_integer: true, in: 1..100_000_000 }, allow_nil: true
  validates :unit, inclusion: { in: [ "pack", *AlternativeGroup::UNITS.keys ] }
  validates :area, length: { maximum: 100 }
  validates :cards, :coupons, length: { maximum: 255 }
  validate :correct_unit

  private

  def correct_unit
    errors.add(:item, :invalid) unless item.present? ^ alternative_group.present?
    return if unit == "pack" || !AlternativeGroup::UNITS.key?(unit)

    compatible = item ? item.public_send(AlternativeGroup::UNITS.fetch(unit)) : alternative_group.try(:unit) == unit
    errors.add(:unit, :invalid) unless compatible
  end
end
