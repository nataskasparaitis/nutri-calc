# frozen_string_literal: true

class Catalog::PackRepair
  def self.call(apply: false)
    listings = StoreItem.confirmed.joins(:store).where(stores: { source: %w[lastmile rimi barbora] },
      items: { package_weight_grams: nil }).where.not(package_volume_ml: nil)
    listings.find_each.filter_map do |listing|
      StoreItem.transaction do
        listing.lock! if apply
        fields = Retail::PackWeight.read(listing.original_name, listing.package_volume_ml)
        next if fields.empty?

        item = Item.lock(apply).find(listing.item_id)
        next if item.deleted_at || item.package_weight_grams || item.package_volume_ml != listing.package_volume_ml
        next if item.name != listing.original_name.squish || listing.package_weight_grams

        item.assign_attributes(fields)
        next unless item.valid?

        if apply
          item.save!
          listing.update!(fields)
        end
        fields.merge(id: item.id, name: item.name, package_volume_ml: item.package_volume_ml.to_f)
      end
    end
  end
end
