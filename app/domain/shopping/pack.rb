# frozen_string_literal: true

class Shopping::Pack
  attr_reader :listing, :price

  def initialize(price, options)
    @listing = price.store_item
    @price = price
    @options = options
  end

  def required(lines)
    amounts = lines.map do |line|
      next line.quantity if line.unit == "packs"

      unit = GroceryItem::UNITS.fetch(line.unit)
      size = listing.public_send(AlternativeGroup::UNITS.fetch(unit))
      return unless size

      line.quantity / size.to_d
    end
    amounts.sum.ceil
  end

  def quote(packs)
    result = Pricing::Quote.for(price: price, **@options.merge(packs: packs))
    return unless result

    result.merge(item_id: listing.item_id, store_id: listing.store_id, listing_id: listing.id, source_url: listing.source_url)
  end
end
