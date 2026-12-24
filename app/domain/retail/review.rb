# frozen_string_literal: true

class Retail::Review
  class Conflict < StandardError; end

  def initialize(row, user)
    @row = row
    @user = user
    @store = row.retail_import.store
  end

  def record(decision, item, revision)
    @store.with_lock do
      @row.lock!
      scope = ListingReview.for_row(@row)
      previous = scope.first
      return previous if previous && previous.decision == decision && previous.item == item && previous.import_row == @row
      raise Conflict unless previous.try(:id).to_s == revision.to_s

      review = scope.create!(decision: decision, item: item, user: @user, import_row: @row)
      correct(review) if @row.state == "published"
      review
    end
  end

  private

  def correct(review)
    listing = StoreItem.lock.find_by(store: @store, external_id: review.external_id)
    return unless listing
    return if review.decision == "reject" && listing.item != review.item

    if review.decision == "link"
      Retail::Identity.check!(listing, review.item, @row.proposal["barcode"])
      listing.update!(item: review.item)
    else
      listing.update!(item: nil)
    end
  end
end
