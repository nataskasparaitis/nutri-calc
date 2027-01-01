# frozen_string_literal: true

module Menus::Reference
  # Scale to an order only when the publisher supplies a matching weight.
  def from_reference(name, url, nutrients, image:, grams:, energy: nil, weighed_note: nil)
    nutrients = nutrients.to_h do |field, value|
      limit = field == :calories_per_portion ? Item::MAX_CALORIES_PER_100G : 100
      [ field, (value if value && value <= limit) ]
    end
    incomplete = nutrients.values.any?(&:nil?)
    if grams&.positive?
      scaled = nutrients.transform_values { |value| (value * grams / 100).round(2) if value }
      note = "The published nutrition panel is incomplete or invalid. Unusable values are unknown." if incomplete
      note ||= energy_warning(energy, nutrients) if energy
      return portion(name, url, scaled, image: image, grams: grams, note: note)
    end
    if nutrients.values.compact.empty?
      return portion(name, url, {}, image: image, note: "The menu omits a portion weight and the nutrition panel.")
    end

    panel = nutrients.transform_keys { |key| key.to_s.sub("_per_portion", "_per_100g").to_sym }
    guidance = weighed_note || "Weigh your portion in grams. The menu does not list a serving weight."
    warning = consistency_note(nutrients, 100) if nutrients.values_at(*Item::PORTION_NUTRIENTS.first(4)).none?(&:nil?)
    note = [ guidance, warning ].compact.join(" ")
    row = portion(name, url, panel, image: image, note: note)
    row[:nutrition_source]["unit"] = "g" if row
    row
  end

  private

  def energy_warning(energy, nutrients)
    kcal, protein, carbs, fat = nutrients.values_at(*Item::PORTION_NUTRIENTS)
    kj = number(energy[/([\d., ]+)\s*kj/i, 1])

    if (kj && (kj / 4.184.to_d - kcal).abs > kcal * 0.05) || ((protein + carbs) * 4 + fat * 9 - kcal).abs > kcal * 0.1
      "The published energy and nutrients disagree. Check this label."
    end
  end
end
