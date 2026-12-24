# frozen_string_literal: true

class StoreItem < ApplicationRecord
  include HasPackage

  has_many :item_prices
  belongs_to :store
  belongs_to :item, optional: true

  validates :external_id, presence: true, length: { maximum: 150 }, uniqueness: { scope: :store_id }
  validates :original_name, presence: true, length: { maximum: 255 }
  validates :source_url, length: { maximum: 2048 }, format: { with: /\Ahttps:\/\/[^\s]+\z/ }
  validate :matching_package, if: :item

  scope :confirmed, -> { joins(:item).merge(Item.active) }

  def details
    attributes.slice("id", "item_id", "store_id", "external_id", "original_name", "source_url", "barcode")
      .merge(package_attributes)
  end

  private

  def matching_package
    HasPackage::FIELDS.each do |field|
      supplied = public_send(field)
      expected = item.public_send(field)
      errors.add(field, :invalid) if supplied && expected && supplied != expected
    end
  end
end
