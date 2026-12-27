# frozen_string_literal: true

class Retail::Label
  FIELDS = {
    "energinė vertė" => :calories_per_100g,
    "riebalai" => :fat_per_100g,
    "angliavandeniai" => :carbohydrate_per_100g,
    "baltymai" => :protein_per_100g,
    "druska" => :salt_per_100g
  }.freeze

  def self.by_volume(values)
    values.transform_keys(Item::NUTRIENTS.zip(Item::VOLUME_NUTRIENTS).to_h)
  end

  # Pack and comparison-price units are not a nutrition declaration.
  def self.reference(values, basis)
    return {} if values.empty?
    return values if basis == "g"
    return by_volume(values) if basis == "ml"

    { unverified_label: values.transform_keys { |key| key.to_s.delete_suffix("_per_100g") } }
  end

  def self.explicit(values, reference)
    basis = reference.to_s.downcase.gsub(/\s+/, "")[/\A100(g|ml)\z/, 1]
    self.reference(values, basis)
  end

  def self.read(table)
    table.css("tr").each_with_object({}) do |row, result|
      name, value = row.css("td").map { |cell| cell.text.squish.downcase }
      key = FIELDS[name]
      next unless key && value

      pattern = key == :calories_per_100g ? /(?:\A|\/)\s*([\d,.]+)\s*kcal\z/ : /\A([\d,.]+)\s*g\z/
      amount = value[pattern, 1]
      result[key] = Float(amount.tr(",", "."), exception: false) if amount
    end.compact
  end
end
