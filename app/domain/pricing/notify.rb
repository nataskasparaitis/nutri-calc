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

      quote = qualified_quote(@price, Time.current)
      notify(quote) if quote && (!state.qualified? || interrupted?(state))
      state.update!(qualified: quote.present?, checked_at: @price.checked_at)
    end
  end

  private

  # Older jobs may be skipped. Replay their eligibility without sending obsolete offers.
  def interrupted?(state)
    @listing.item_prices.where("checked_at > ? AND checked_at < ?", state.checked_at, @price.checked_at)
      .order(:checked_at).any? { |price| !qualified_quote(price, price.checked_at) }
  end

  def qualified_quote(price, at)
    packs = @watch.target_cents ? 1 : (price.buy || 1)
    quote = Pricing::Quote.for(price: price, at: at, packs: packs,
      cards: @watch.cards.split(","), coupons: @watch.coupons.split(","))
    quote if quote && qualifies?(quote)
  end

  def qualifies?(quote)
    return quote[:promotion] if @watch.target_cents.nil?
    return quote[:total_cents] <= @watch.target_cents if @watch.unit == "pack"

    rate = Pricing::UnitPrice.new(@listing, quote).rates[@watch.unit.to_sym]
    rate.present? && rate * 100 <= @watch.target_cents
  end

  def notify(quote)
    PriceNotification.create!(price_watch: @watch, offer: {
      store: @listing.store.details, listing: @listing.details, name: @listing.item.name,
      cards: @watch.cards.split(","), coupons: @watch.coupons.split(","),
      quote: quote, eur_per: Pricing::UnitPrice.for(@listing, quote)
    })
  end
end
