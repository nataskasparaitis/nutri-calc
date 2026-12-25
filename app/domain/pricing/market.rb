# frozen_string_literal: true

class Pricing::Market
  def initialize(stores, options)
    @stores = stores
    @options = options
  end

  def offers(items)
    listings = StoreItem.quotable.where(item: items, store: @stores)
    prices = ItemPrice.latest.where(store_item: listings).index_by(&:store_item_id)
    listings.includes(:store).filter_map do |listing|
      packs = block_given? ? yield(listing) : @options.fetch(:packs)
      next unless packs

      price = prices[listing.id]
      next unless price

      price.store_item = listing
      quote = Pricing::Quote.for(price: price, **@options.merge(packs: packs))
      next unless quote

      {
        item_id: listing.item_id, store: listing.store.details, listing: listing.details,
        quote: quote, available: true, eur_per: Pricing::UnitPrice.for(listing, quote)
      }
    end
  end

  def compare(item)
    ranked = offers(item).sort_by { |row| [ row[:quote][:total_cents], row[:listing]["id"] ] }
    minimum = ranked.first.try(:dig, :quote, :total_cents)
    winners = ranked.take_while { |row| row[:quote][:total_cents] == minimum }
    {
      offers: ranked, cheapest_store_ids: winners.map { |row| row[:store][:id] }.uniq,
      missing_store_ids: @stores.map(&:id) - ranked.map { |row| row[:store][:id] }
    }
  end
end
