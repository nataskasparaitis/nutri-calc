# frozen_string_literal: true

class Retail::Identity
  class Conflict < StandardError; end

  def self.check!(listing, item, *barcodes)
    item.lock!
    rejected = ListingReview.rejected(listing.store, listing.external_id)
    raise Conflict if item.deleted_at || rejected.include?(item.id)

    [ listing.barcode, *barcodes ].compact.uniq.each do |barcode|
      raise Conflict unless Items::Barcode.valid?(barcode) && item.gtin == barcode.rjust(14, "0")
    end
  end
end
