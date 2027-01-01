# frozen_string_literal: true

# Counts in an existing diary entry always use the sizes stored with that batch.
module Nutrition::IngredientServings
  def self.capture(line)
    item = line.item
    unit = line.millilitres ? "millilitres" : "grams"
    sizes = item.serving_unit == unit ? item.serving_sizes : []
    if (measure = line.measure)
      # A recipe may still use the original slice after a label change.
      sizes.unshift({ "name" => measure.fetch("serving_name"), unit => measure.fetch("serving_#{unit}") })
    end
    return {} if sizes.empty?

    { "serving_sizes" => sizes.uniq { |size| size.fetch("name") }, "measure" => measure }.compact
  end

  def self.adjust(row, selection)
    size = Array(row["serving_sizes"]).find { |option| option.fetch("name") == selection.fetch(:name) }
    raise ActionController::ParameterMissing, :serving_name unless size

    count = selection.fetch(:count)
    unit = row.key?("millilitres") ? "millilitres" : "grams"
    amount = size.fetch(unit).to_d * count
    unless amount <= RecipeItem::MAX_GRAMS && amount == amount.round(2)
      raise ActionController::ParameterMissing, :ingredient_servings
    end

    measure = { "serving_name" => size.fetch("name"), "serving_#{unit}" => size.fetch(unit), "servings" => count.to_f }
    row.merge(unit => amount.to_s, "measure" => measure)
  end

  def self.version(row)
    return unless row["serving_sizes"]

    unit = row.key?("millilitres") ? "millilitres" : "grams"
    sizes = row.fetch("serving_sizes").map { |size| [ size.fetch("name"), size.fetch(unit).to_d.to_s ] }
    [ sizes, row.dig("measure", "serving_name") ]
  end
end
