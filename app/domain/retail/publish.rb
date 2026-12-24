# frozen_string_literal: true

class Retail::Publish
  FIELDS = [ :name, :barcode, :image_url, *HasPackage::FIELDS, *Item::NUTRIENTS ].freeze
  class Conflict < StandardError; end

  def initialize(row)
    @row = row
    @store = row.retail_import.store
  end

  def call(input)
    @store.with_lock do
      @row.lock!
      return :skipped unless @row.state == "preview"
      raise Conflict unless @store.enabled?

      review = ListingReview.for_row(@row).first
      raise Conflict unless review && review.import_row_id == @row.id && review.id.to_s == input[:revision].to_s

      @data = @row.proposal.deep_symbolize_keys.merge(input.fetch(:corrections, {}).symbolize_keys)
      publish(review)
    end
  rescue Conflict, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    :failed
  end

  private

  def publish(review)
    raise Conflict if review.decision == "reject"

    listing = StoreItem.find_or_initialize_by(store: @store, external_id: @data.fetch(:external_id))
    status = listing.new_record? ? :linked : :updated
    item = review.item
    if item
      validate_link!(item)
    else
      item = Item.create!(@data.slice(*FIELDS).merge(creator: @row.retail_import.user))
      status = :created
    end

    listing.update!(@data.slice(:source_url, :barcode, *HasPackage::FIELDS).merge(item: item, original_name: @row.proposal.fetch("name")))
    if @data[:price]
      listing.item_prices.create!(@data[:price].slice(*ItemPrice::FIELDS).merge(checked_at: @row.updated_at))
    end
    @row.update!(state: "published")
    status
  end

  def validate_link!(item)
    item.lock!
    raise Conflict if item.deleted_at || ListingReview.rejected(@store, @data[:external_id]).include?(item.id)

    barcode = @data[:barcode]
    return if barcode.blank?

    raise Conflict unless Items::Barcode.valid?(barcode) && item.gtin == barcode.rjust(14, "0")
  end
end
