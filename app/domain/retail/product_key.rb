# frozen_string_literal: true

# A candidate key, not proof of identity. Preserve percentages, flavours, pack count and units.
class Retail::ProductKey
  PACK = /(?<![\d.,])(?:\d+\s*[x×]\s*)?\d+(?:[.,]\d+)?\s*(?:kg|g|ml|l|vnt)\.?\s*\z/i

  def self.for(name, package)
    text = name.downcase.unicode_normalize(:nfc).strip
    size = HasPackage::FIELDS.map { |field| package[field].to_d }
    suffix = text[PACK]
    parsed = Retail::Quantity.parse(suffix)
    if parsed.any? && parsed.all? { |key, value| value.to_d == package[key].to_d }
      text = text.delete_suffix(suffix)
    end
    tokens = text.gsub(/(?<=\d),(?=\d)/, ".").scan(/\p{L}+|\d+(?:\.\d+)?|[%+]/)
    [ tokens.sort, size ]
  end
end
