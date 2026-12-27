# frozen_string_literal: true

class Retail::Publish
  FIELDS = [ :name, :barcode, :image_url, *HasPackage::FIELDS, *Item::LABEL_FIELDS ].freeze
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

      review = decision_for(input)

      @data = @row.proposal.deep_symbolize_keys.merge(input.fetch(:corrections, {}).symbolize_keys)
      publish(review)
    end
  rescue Conflict, Retail::Review::Conflict, Retail::Identity::Conflict, ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    :failed
  end

  private

  def decision_for(input)
    if input.key?(:decision)
      decision = input[:decision]
      raise Conflict unless %w[link separate].include?(decision)

      if decision == "link"
        raise Conflict unless input[:item_id].to_s.match?(/\A[1-9]\d{0,17}\z/)

        item = Item.active.find(input[:item_id])
      end
      return Retail::Review.new(@row, @row.retail_import.user).record(decision, item, input[:revision])
    end

    review = ListingReview.for_row(@row).first
    raise Conflict unless review && review.import_row_id == @row.id && review.id.to_s == input[:revision].to_s

    review
  end

  def publish(review)
    raise Conflict if review.decision == "reject"

    listing = StoreItem.find_or_initialize_by(store: @store, external_id: @data.fetch(:external_id))
    status = listing.new_record? ? :linked : :updated
    item = review.item
    if item
      Retail::Identity.check!(listing, item, @row.proposal["barcode"], @data[:barcode])
    else
      item = Item.new(@data.slice(*FIELDS).merge(creator: @row.retail_import.user, category: Items::Category.for(**@data)))
      item.mark_label_manual if item.slice(*Item::LABEL_FIELDS).compact.any?
      item.save!
      CatalogPhotoJob.schedule(item)
      status = :created
    end

    listing.update!(@data.slice(:source_url, :barcode, *HasPackage::FIELDS).merge(item: item, original_name: @row.proposal.fetch("name")))
    Catalog::UnitReview.queue(listing, @data)
    if @data[:price]
      listing.item_prices.create!(@data[:price].slice(*ItemPrice::FIELDS).merge(checked_at: @row.updated_at))
    end
    @row.update!(state: "published")
    status
  end
end
