# frozen_string_literal: true

# A scan is evidence for review only. Ignore ambiguous bases, multiple columns,
# thresholds and duplicate rows rather than guessing which column to use.
class Catalog::PhotoLabel
  ROWS = {
    calories: /\A(?:energ(?:y|inė vertė|ine verte))\s*:? *(?:[\d.,]+\s*kj\s*\/?\s*)?([\d.,]+)\s*kcal\z/i,
    fat: /\A(?:fat|riebalai)\s*:? *([\d.,]+)\s*g\z/i,
    carbohydrate: /\A(?:carbohydrates?|angliavandeniai)\s*:? *([\d.,]+)\s*g\z/i,
    protein: /\A(?:proteins?|baltymai)\s*:? *([\d.,]+)\s*g\z/i,
    salt: /\A(?:salt|druska)\s*:? *([\d.,]+)\s*g\z/i
  }.freeze

  def self.read(text)
    lines = text.lines.map(&:squish)
    return {} if text.match?(/(?:g\s*\/\s*ml|ml\s*\/\s*g|per serving|porcij)/i)

    units = text.downcase.scan(/\b100\s*(ml|g)\b/).flatten
    return {} unless units.one?

    ROWS.each_with_object({}) do |(name, pattern), values|
      matches = lines.filter_map { |line| line[pattern, 1] }
      next unless matches.one? && matches.first.match?(/\A\d{1,3}(?:[.,]\d{1,2})?\z/)

      amount = matches.first.tr(",", ".").to_f
      next if amount > (name == :calories ? 999.99 : 100)

      values[:"#{name}_per_100#{units.first}"] = amount
    end
  end
end
