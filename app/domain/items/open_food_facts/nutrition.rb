# frozen_string_literal: true

# Keep a single label's reference unit alongside the legacy nutrient keys.
# Open Food Facts uses the _100g suffix even for values per 100 ml.
class Items::OpenFoodFacts::Nutrition
  def self.read(product)
    nutrition = product["nutrition"]
    sets = nutrition["input_sets"] if nutrition.is_a?(Hash)
    return legacy(product) if sets.nil? || sets == []

    panels = Array(sets).select { |set| packaging?(set) }
    return { nutrition_data_per: nil, nutriments: {} } unless panels.one?

    panel = panels.first
    { nutrition_data_per: panel["per"], nutriments: amounts(panel["nutrients"]) }
  end

  def self.legacy(product)
    fields = product["nutriments"]
    fields = {} unless fields.is_a?(Hash)
    values = fields.slice(*Items::OpenFoodFacts::NUTRIENTS).select { |_, value| valid?(value) }
    basis = product["nutrition_data_per"]
    { nutrition_data_per: basis.is_a?(String) ? basis : nil, nutriments: values }
  end

  def self.packaging?(set)
    set.is_a?(Hash) && set["source"] == "packaging" && set["preparation"] == "as_sold" &&
      set["per_quantity"] == 100 && %w[g ml].include?(set["per_unit"]) && set["per"] == "100#{set["per_unit"]}"
  end

  def self.amounts(fields)
    return {} unless fields.is_a?(Hash)

    Items::OpenFoodFacts::NUTRIENTS.each_with_object({}) do |key, result|
      name = key.delete_suffix("_100g")
      entry = fields[name]
      next unless entry.is_a?(Hash) && [ nil, "", "=" ].include?(entry["modifier"])
      next unless entry["unit"] == (name == "energy-kcal" ? "kcal" : "g")

      result[key] = entry["value"] if valid?(entry["value"])
    end
  end

  def self.valid?(value)
    value.is_a?(Numeric) && value.finite? && value >= 0
  end

  private_class_method :legacy, :packaging?, :amounts, :valid?
end
