# frozen_string_literal: true

# Compare only a same-pack shortlist. Read current image URLs in a batch so
# replacing a photo immediately disqualifies its previous fingerprint.
class Catalog::VisualMatch
  REVIEW = 0.15
  STRONG = 0.075
  CONFLICT = 0.70
  GENERIC = %w[gerimas alus vynas baltasis raudonasis sausas pienas jogurtas surelis
    varske sokoladas saldainis duona makaronas desra desrele kava vanduo].freeze

  def self.distances(fingerprint, items)
    return {} unless fingerprint

    keys = items.filter_map { |item| [ CatalogPhoto.key(item.image_url), item.id ] if item.image_url }
    photos = CatalogPhoto.where(url_key: keys.map(&:first)).pluck(:url_key, :fingerprint).to_h
    keys.each_with_object({}) do |(key, id), scores|
      other = photos[key]
      scores[id] = Catalog::PhotoDistance.between(fingerprint, other) if other
    end
  end

  def self.possible?(key, name)
    return false unless key.pack == name.pack && key.pack.first(2).any?(&:positive?)
    return false unless key.variants == name.variants
    return false if key.numbers.any? && name.numbers.any? && key.numbers != name.numbers

    common = (key.terms & name.terms) - GENERIC
    common.any? { |word| word.length >= 4 }
  end

  def self.supports?(key, name, distance)
    return false unless distance && distance <= STRONG && possible?(key, name)

    key.numbers == name.numbers && key.terms.size >= 2 && key.terms == name.terms
  end
end
