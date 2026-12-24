# frozen_string_literal: true

class Pricing::Trend
  def initialize(listing, options)
    @listing = listing
    @options = options
    @now = options[:at].in_time_zone("Vilnius")
  end

  def call
    first = @now.to_date - 30
    start = first.in_time_zone("Vilnius")
    history = @listing.item_prices.where(checked_at: start..@now).order(checked_at: :desc).map { |price| entry(price) }
    previous = history.drop(1).select { |row| row[:same_pack] }.filter_map { |row| row[:total_cents] }
    current = unless @listing.failure == "ambiguous"
      Pricing::Quote.for(price: @listing.item_prices.order(checked_at: :desc).first, **@options)
    end
    {
      store: @listing.store.details, history: history, current: current,
      previous_low_cents: previous.min, sparse: previous.size < 2,
      missing_dates: (first..@now.to_date).to_a - history.pluck(:date)
    }
  end

  private

  def entry(price)
    quote = Pricing::Quote.for(price: price, **@options.merge(at: price.checked_at))
    {
      date: price.checked_at.in_time_zone("Vilnius").to_date,
      price: price.details(price.checked_at), total_cents: quote.try(:[], :total_cents),
      same_pack: price.package.present? && price.package == @listing.package_attributes.stringify_keys
    }
  end
end
