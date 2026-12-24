# frozen_string_literal: true

class ItemPrice < ApplicationRecord
  belongs_to :store_item

  MONEY = %i[price_cents discount_price_cents advertised_price_cents].freeze
  CONDITIONS = %i[loyalty coupon buy pay limit_packs store_terms].freeze
  FIELDS = [ *MONEY, *CONDITIONS, :valid_from, :valid_until, :available ].freeze
  MAX_AGE = 48.hours

  after_create_commit { EvaluateWatchesJob.perform_later(id) }

  before_create { self.package = store_item.package_attributes.stringify_keys }

  validates(*MONEY, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 100_000_000 }, allow_nil: true)
  validates :checked_at, presence: true
  validates :available, inclusion: { in: [ true, false ] }
  validates :store_terms, length: { maximum: 255 }
  validates :loyalty, :coupon, length: { in: 1..100 }, allow_nil: true
  validates :buy, :pay, :limit_packs, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 10_000 }, allow_nil: true
  validate :consistent_prices

  scope :latest, -> {
    where(<<~SQL)
      NOT EXISTS (
        SELECT 1 FROM item_prices AS newer
        WHERE newer.store_item_id = item_prices.store_item_id
        AND newer.checked_at > item_prices.checked_at
      )
    SQL
  }

  def current?(at)
    return false if store_terms.present? && store_item.store.source == "maxima" && !store_terms.split(", ").include?(store_item.store.area)

    available && checked_at.between?(at - MAX_AGE, at) && (offer_active?(at) || !promotion_only?)
  end

  def promotion_only?
    Store::SOURCES.fetch(store_item.store.source).last == "promotions"
  end

  def offer_active?(at)
    (valid_from.nil? || valid_from <= at) && (valid_until.nil? || valid_until > at)
  end

  def effective_price(at)
    return unless current?(at)
    return if promotion_only? && (loyalty || coupon || buy)
    return price_cents unless offer_active?(at) && loyalty.nil? && coupon.nil? && buy.nil?

    discount_price_cents || advertised_price_cents || price_cents
  end

  def details(at)
    attributes.merge("effective_price_cents" => effective_price(at))
  end

  private

  def consistent_prices
    errors.add(:buy, :invalid) if buy && (discount_price_cents || advertised_price_cents || price_cents.nil?)
    errors.add(:discount_price_cents, :invalid) if price_cents && discount_price_cents && discount_price_cents >= price_cents
    errors.add(:advertised_price_cents, :invalid) if advertised_price_cents && (price_cents || discount_price_cents)
    errors.add(:valid_until, :invalid) if valid_from && valid_until && valid_until <= valid_from
    errors.add(:buy, :invalid) if (buy || pay) && !(buy && pay && pay < buy)
  end
end
