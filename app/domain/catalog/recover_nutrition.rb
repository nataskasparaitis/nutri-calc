# frozen_string_literal: true

class Catalog::RecoverNutrition
  def self.scope(listings)
    missing = Item::NUTRIENTS.zip(Item::VOLUME_NUTRIENTS).map do |grams, volume|
      Item.arel_table[grams].eq(nil).and(Item.arel_table[volume].eq(nil))
    end
    listings.where(missing.reduce(:or))
  end

  def self.call(listing, data, dry_run:)
    if data[:unverified_label]
      listing.item.lock! unless dry_run
      return Catalog::UnitReview.queue(listing, data, dry_run: dry_run) || "unchanged"
    end

    Catalog::NutritionFill.new(listing.item, source: listing.store.source, name: listing.original_name,
      url: listing.source_url, nutrients: data).call(dry_run: dry_run)
  end
end
