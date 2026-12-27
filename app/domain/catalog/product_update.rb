# frozen_string_literal: true

class Catalog::ProductUpdate
  def initialize(listing, data)
    @listing = listing
    @data = data
  end

  def call(dry_run:)
    item = @listing.item
    item.lock!
    baseline = CatalogSnapshot.find_or_initialize_by(item: item)
    if baseline.new_record?
      baseline.assign_attributes(store_item: @listing, recorded: {})
    elsif baseline.store_item_id != @listing.id
      return "other_source"
    end

    changes = baseline.changes_for(@data)
    if @data[:barcode] && item.barcode.nil?
      return "review" unless Catalog::BarcodeRecovery.compatible?(@listing, @data)

      item.barcode = @data[:barcode]
    end
    package = @data.slice(*HasPackage::FIELDS).compact.select { |key, _| item[key].nil? }
    item.assign_attributes(changes.merge(package))
    return "unchanged" unless item.changed?
    return "review" unless item.valid?

    unless dry_run
      recovered = item.barcode_changed?
      begin
        item.save!
        CatalogPhotoJob.schedule(item)
      rescue ActiveRecord::RecordNotUnique
        return "review"
      end
      @listing.update!(barcode: item.barcode) if recovered
      baseline.recorded = baseline.recorded.merge(item.attributes.slice(*changes.keys.map(&:to_s)))
      baseline.save!
    end
    "updated"
  end
end
