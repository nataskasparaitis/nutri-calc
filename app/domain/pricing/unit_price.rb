# frozen_string_literal: true

class Pricing::UnitPrice
  def self.for(listing, quote)
    new(listing, quote).rates.transform_values { |rate| rate.round(2).to_f }
  end

  def initialize(listing, quote)
    @listing = listing
    @pack_eur = quote.fetch(:total_cents).to_d / (100 * quote.fetch(:packs))
  end

  # Package quantities describe the entire pack, including all inner units.
  def rates
    quantities = {
      kg: @listing.package_weight_grams && @listing.package_weight_grams / 1000,
      litre: @listing.package_volume_ml && @listing.package_volume_ml / 1000,
      piece: @listing.package_count
    }
    quantities.compact.transform_values { |quantity| @pack_eur / quantity }
  end
end
