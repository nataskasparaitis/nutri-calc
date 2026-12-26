# frozen_string_literal: true

# A comparison price by litre can coexist with a net weight in the product title.
# Only take an unambiguous trailing weight. Never infer grams from millilitres.
class Retail::PackWeight
  WEIGHT = /(?:\A|(?<!\d),|\s|(?<=\/))(\d{1,6}(?:[.,]\d{1,2})?\s*(?:kg|g))\.?\s*\z/i
  OTHER_SIZE = /\d\s*(?:[x×*]|(?:kg|g|l|ml)\b|[-–])|[\/×*]\s*\z/i

  def self.read(name, volume)
    match = WEIGHT.match(name.squish)
    return {} unless match && volume

    prefix = match.pre_match.rstrip
    pair = /(?:,|\s)(\d+(?:[.,]\d+)?\s*(?:ml|l))\s*\/\s*\z/i.match(prefix)
    if pair
      return {} unless Retail::Quantity.parse(pair[1])[:package_volume_ml] == volume

      prefix = pair.pre_match
    end
    return {} if prefix.blank? || OTHER_SIZE.match?(prefix)

    Retail::Quantity.parse(match[1]).select { |_, grams| grams.positive? && grams < 10_000_000 }
  end
end
