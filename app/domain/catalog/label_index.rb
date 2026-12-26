# frozen_string_literal: true

# Compare only products that share a pack measurement and a name token.
# Preserve brand, flavour, fat percentage and other distinguishing words.
# Names alone only produce review candidates.
class Catalog::LabelIndex
  MEASURES = %i[package_weight_grams package_volume_ml].freeze

  def initialize
    @index = Hash.new { |hash, key| hash[key] = [] }
  end

  def add(name, pack, reference)
    words = tokens(name)
    entry = [ words, reference ]
    keys(words, pack).each { |key| @index[key] << entry }
  end

  def find(item)
    words = tokens(item.name)
    matches = keys(words, item.package_attributes).flat_map { |key| @index.fetch(key, []) }.uniq
    matches.filter_map do |other, reference|
      shared = (words & other).length
      next unless shared >= 2 || words == other

      score = 2.0 * shared / (words.length + other.length)
      [ score, reference ] if score >= 0.7
    end.sort_by(&:first).reverse.map(&:last)
  end

  private

  def tokens(name)
    name.downcase.unicode_normalize(:nfd).gsub(/\p{M}/, "")
      .gsub(/\d+(?:[.,]\d+)?\s*(?:kg|g|l|ml)\b/, " ").scan(/\p{L}{2,}|\d+(?:[.,]\d+)?/).uniq.sort
  end

  def keys(words, pack)
    dimensions = pack.slice(*MEASURES).compact.map { |unit, size| [ unit, size.to_d ] }
    dimensions.product(words)
  end
end
