# frozen_string_literal: true

class Pricing::Notify
  def initialize(watch, price)
    @watch = watch
    @price = price
    @listing = price.store_item
  end

  def call
    @watch.with_lock do
      state = WatchState.find_or_initialize_by(price_watch: @watch, store_item: @listing)
      return if @watch.paused? || (state.persisted? && state.checked_at >= @price.checked_at)

      quote = Pricing::Quote.for(price: @price, at: Time.current, packs: 1,
        cards: @watch.cards.split(","), coupons: @watch.coupons.split(","))
      qualifies = quote.present? && qualifies?(quote)
      notify(quote) if qualifies && !state.qualified?
      state.update!(qualified: qualifies, checked_at: @price.checked_at)
    end
  end

  private

  def qualifies?(quote)
    return quote[:savings_cents].to_i.positive? if @watch.target_cents.nil?
    return quote[:total_cents] <= @watch.target_cents if @watch.unit == "pack"

    rate = Pricing::UnitPrice.new(@listing, quote).rates[@watch.unit.to_sym]
    rate.present? && rate * 100 <= @watch.target_cents
  end

  def notify(quote)
    PriceNotification.create!(price_watch: @watch, offer: {
      store: @listing.store.details, listing: @listing.details, name: @listing.item.name,
      quote: quote, eur_per: Pricing::UnitPrice.for(@listing, quote)
    })
  end
end
