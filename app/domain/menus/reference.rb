# frozen_string_literal: true

module Menus::Reference
  # The publisher provides a per-100 label, but the diary logs an order.
  def from_reference(name, url, nutrients, image:, grams:, energy: nil)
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
    return portion(name, url, {}, image: image, note: "The menu omits a portion weight and some reference values.") if incomplete

    kcal, protein, carbs, fat, salt = nutrients.values_at(*Item::PORTION_NUTRIENTS).map(&:to_f)
    note = "No portion weight published. Per 100 g: #{kcal} kcal, #{protein} g protein, #{carbs} g carbs, #{fat} g fat, #{salt} g salt."
    portion(name, url, {}, image: image, note: note)
  end
  private

  def energy_warning(energy, nutrients)
    kcal, protein, carbs, fat = nutrients.values_at(*Item::PORTION_NUTRIENTS)
    kj = number(energy[/([\d., ]+)\s*kj/i, 1])
    return unless kcal&.positive? && protein && carbs && fat

    if (kj && (kj / 4.184.to_d - kcal).abs > kcal * 0.05) || ((protein + carbs) * 4 + fat * 9 - kcal).abs > kcal * 0.1
      "The published energy and nutrients disagree. Check this label."
    end
  end
end
