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

    if (data[:unverified_label] || data.key?(:review_quantity)) && Catalog::LabelAudit.pack_conflict?(data[:name], data)
      return "review"
    end
    name = display_name(data)
    item = resolve(data.merge(name: name))
    return "review" if item && StoreItem.exists?(store: @store, item: item)

    item ||= Item.new(data.slice(*Retail::Publish::FIELDS).merge(name: name, creator: @run.user, category: Items::Category.for(**data)))
    if item.new_record? && item.slice(*Item::LABEL_FIELDS).compact.any?
      item.nutrition_source = { status: "imported", source: @store.source, url: data[:source_url], unit: item.volume_label? ? "ml" : "g" }
    end
    listing = StoreItem.new(store: @store, item: item, original_name: data[:name],
      **data.slice(:external_id, :source_url, :barcode, *HasPackage::FIELDS))
    price = observation(listing, data[:price], checked_at)
    return "review" unless item.valid? && listing.valid?
    return "review" if price && !price.valid?
    return "excluded" if price_required? && !(price && price.current?(Time.current))

    outcome = item.new_record? ? "created" : "linked"
    save(listing, price, outcome, data) unless @run.dry_run
    outcome
  rescue Ambiguous, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    "review"
  end

  private

  def display_name(data)
    name = Catalog::ProductName.display(data.fetch(:name))
    net = data[:original_quantity]
    name += ", #{net}" if price_required? && net.present? && !name.downcase.delete(" ").end_with?(net.downcase.delete(" "))
    name
  end

  def price_required?
    @store.details[:coverage] == "promotions"
  end

  def resolve(data)
    by_code = barcode_match(data) if data[:barcode]
    return by_code if by_code

    matches = @index.candidates(data, store_id: @store.id)
    return if matches.empty?

    raise Ambiguous unless matches.one?

    item = matches.first.lock!
    raise Ambiguous unless Catalog::Duplicates.compatible?(item, data)

    item
  end

  def barcode_match(data)
    raise Ambiguous unless Items::Barcode.valid?(data[:barcode])

    item = Item.active.lock.find_by(gtin: data[:barcode].rjust(14, "0"))
    return unless item

    # StoreItem checks conflicting values for shared dimensions. Also
    # reject disjoint measurements, such as a 500 g food and a 500 ml offer.
    measures = %i[package_weight_grams package_volume_ml]
    known = item.package_attributes.keys & measures
    supplied = data.compact.keys & measures
    raise Ambiguous if known.any? && supplied.any? && !known.intersect?(supplied)

    item
  end

  def observation(listing, price, checked_at)
    return unless price

    ItemPrice.new(price.slice(*ItemPrice::FIELDS).merge(checked_at: checked_at, store_item: listing))
  end

  def save(listing, price, outcome, data)
    ApplicationRecord.transaction(requires_new: true) do
      listing.save!
      CatalogSnapshot.capture!(listing) if outcome == "created"
      Catalog::UnitReview.queue(listing, data)
      price&.save!
    end
  end
end
