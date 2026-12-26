# frozen_string_literal: true

class Retail::Label
  FIELDS = {
    "energinė vertė" => :calories_per_100g,
    "riebalai" => :fat_per_100g,
    "angliavandeniai" => :carbohydrate_per_100g,
    "skaidulinės medžiagos" => :fiber_per_100g,
    "skaidulos" => :fiber_per_100g,
    "maistinės skaidulos" => :fiber_per_100g,
    "baltymai" => :protein_per_100g,
    "druska" => :salt_per_100g
  }.freeze

  def self.by_volume(values)
    values.transform_keys(Item::NUTRIENTS.zip(Item::VOLUME_NUTRIENTS).to_h)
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
