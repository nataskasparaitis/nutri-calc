# frozen_string_literal: true

class Catalog::Publisher
  class Ambiguous < StandardError; end

  def initialize(run)
    @run = run
    @store = run.store
    @index = Catalog::Duplicates.new
  end

  def call(data, checked_at)
    return "excluded" unless data
    return "unavailable" if data.dig(:price, :available) == false
    return "existing" if StoreItem.exists?(store: @store, external_id: data[:external_id])
    return "review" if ListingReview.exists?(store: @store, external_id: data[:external_id])

    name = display_name(data)
    item = resolve(data.merge(name: name))
    return "review" if item && StoreItem.exists?(store: @store, item: item)

    item ||= Item.new(data.slice(*Retail::Publish::FIELDS).merge(name: name, creator: @run.user, category: Items::Category.for(**data)))
    listing = StoreItem.new(store: @store, item: item, original_name: data[:name],
      **data.slice(:external_id, :source_url, :barcode, *HasPackage::FIELDS))
    price = observation(listing, data[:price], checked_at)
    return "review" unless item.valid? && listing.valid?
    return "review" if price && !price.valid?
    return "excluded" if price_required? && !(price && price.current?(Time.current))

    outcome = item.new_record? ? "created" : "linked"
    save(listing, price, outcome) unless @run.dry_run
    outcome
  rescue Ambiguous, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    "review"
  end

  private

  def display_name(data)
    name = data.fetch(:name).delete("*").squish
    net = data[:original_quantity]
    name += ", #{net}" if price_required? && net.present? && !name.downcase.delete(" ").end_with?(net.downcase.delete(" "))
    name
  end

  def price_required?
    @store.details[:coverage] == "promotions"
  end

  def resolve(data)
    if data[:barcode]
      raise Ambiguous unless Items::Barcode.valid?(data[:barcode])

      by_code = Item.active.find_by(gtin: data[:barcode].rjust(14, "0"))
      return by_code if by_code
    end

    matches = @index.candidates(data)
    return if matches.empty?

    raise Ambiguous unless matches.one? && Catalog::Duplicates.compatible?(matches.first, data)

    matches.first
  end

  def observation(listing, price, checked_at)
    return unless price

    ItemPrice.new(price.slice(*ItemPrice::FIELDS).merge(checked_at: checked_at, store_item: listing))
  end

  def save(listing, price, outcome)
    ApplicationRecord.transaction(requires_new: true) do
      listing.save!
      CatalogSnapshot.capture!(listing) if outcome == "created"
      price&.save!
    end
  end
end
