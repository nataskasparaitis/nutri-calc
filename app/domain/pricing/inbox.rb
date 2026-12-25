# frozen_string_literal: true

class Pricing::Inbox
  def initialize(records, at: Time.current)
    @records = records
    @at = at
  end

  def call
    ids = @records.map { |row| row.offer.dig("listing", "id") }
    listings = StoreItem.quotable.where(id: ids)
    prices = ItemPrice.latest.where(store_item: listings).preload(store_item: :store).index_by(&:store_item_id)
    @records.map do |row|
      price = prices[row.offer.dig("listing", "id")]
      row.attributes.merge("status" => status(row.offer, price))
    end
  end

  private

  def status(offer, price)
    return "unavailable" unless price && price.store_item.item_id == offer.dig("listing", "item_id")

    original = offer.fetch("quote")
    # Earlier alerts did not store watch options. Only infer conditions on an earned promotion.
    terms = original["promotion"] ? original.fetch("conditions") : {}
    quote = Pricing::Quote.for(price: price, packs: original.fetch("packs"), at: @at,
      cards: offer.fetch("cards") { Array(terms["loyalty"]) },
      coupons: offer.fetch("coupons") { Array(terms["coupon"]) })
    return "unavailable" unless quote

    quote[:total_cents] == original["total_cents"] && quote[:conditions] == original["conditions"] ? "current" : "changed"
  end
end
