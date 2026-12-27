# frozen_string_literal: true

# A correction replaces one whole panel. Never mix reference units, fill over
# missing OCR rows, or treat a barcode scanned from a package as authoritative.
class Catalog::LabelCorrection
  REASON = "label_correction"
  FIELDS = Item::LABEL_FIELDS.map(&:to_s).freeze

  def initialize(match)
    @match = match
    @code = match.proposed["barcode"]
    @panel = match.proposed.slice(*FIELDS)
  end

  def compatible?(item)
    if @code
      return false if item.barcode || !Items::Barcode.valid?(@code) || Item.active.exists?(gtin: @code.rjust(14, "0"))
      return true if @panel.empty?
    end
    fields = @panel.key?("calories_per_100ml") ? Item::VOLUME_NUTRIENTS : Item::NUTRIENTS
    return false unless @panel.keys.sort == fields.map(&:to_s).sort

    @panel.all? do |key, n|
      n.is_a?(Numeric) && n.finite? && n == n.round(2) &&
        n.between?(0, key.start_with?("calories") ? Item::MAX_CALORIES_PER_100G : 100)
    end && @panel.values_at(*fields[1..3].map(&:to_s)).sum <= 102
  end

  def apply!(item)
    changes = {}
    changes[:barcode] = @code if @code
    if @panel.any?
      changes.merge!(FIELDS.index_with(nil).merge(@panel))
      changes[:nutrition_estimate] = nil
      changes[:nutrition_source] = { status: "verified", source: @match.source, url: @match.source_url,
        unit: @panel.key?("calories_per_100ml") ? "ml" : "g" }
    end
    item.update!(changes)
  rescue ActiveRecord::RecordNotUnique
    raise Catalog::MatchReview::Changed
  end
end
