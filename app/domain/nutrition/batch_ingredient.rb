# frozen_string_literal: true

# Snapshot the same label and serving definitions for saved and one-off ingredients.
module Nutrition::BatchIngredient
  def self.capture(line)
    item = line.item
    row = { "item_id" => line.item_id, "name" => item.name, "estimate" => item.nutrition_estimate }.compact
      .merge(Nutrition::IngredientServings.capture(line))
    if line.millilitres
      label = Nutrition::Calculate.volume(item).fetch(:totals)
      ratio = item.package_weight_grams / item.package_volume_ml if item.package_weight_grams && item.package_volume_ml
      row.merge("millilitres" => line.millilitres.to_s, "grams_per_ml" => ratio&.to_s,
        "per_100ml" => label.transform_values { |v| v&.to_s })
    else
      label = Nutrition::Calculate.for(source: item).fetch(:totals)
      row.merge(
        "grams" => line.grams.to_s, "per_100g" => label.transform_values { |v| v&.to_s },
        "volume_label" => unconverted_label(item, label)).compact
    end
  end

  def self.extras(versions, rows)
    ids = versions.keys
    raise ActionController::ParameterMissing, :extra_ingredients if ids.intersect?(rows.pluck("item_id"))

    items = Item.active.where(id: ids).index_by(&:id)
    ids.map do |id|
      item = items[id]
      raise Nutrition::RecipeBatch::Changed unless item && !item.restaurant? && item.ingredient_version == versions.fetch(id)

      # Start at zero. The normal batch validation applies the requested amount and unit.
      unit = item.volume_label? ? :millilitres : :grams
      capture(RecipeItem.new(item: item, unit => 0)).merge("extra" => true)
    end
  end

  def self.unconverted_label(item, per_100g)
    return if per_100g.any? { |_, value| value } || !item.volume_label?

    values = Nutrition::Calculate.volume(item).fetch(:totals)
    return if values.compact.empty?

    { "per_100ml" => Nutrition::Calculate.numbers(values),
      "package_weight_grams" => item.package_weight_grams&.to_f,
      "package_volume_ml" => item.package_volume_ml&.to_f }.compact
  end
  private_class_method :unconverted_label
end
