# frozen_string_literal: true

# Counts in an existing diary entry always use the sizes stored with that batch.
module Nutrition::IngredientServings
  def self.capture(line)
    item = line.item
    sizes = Array(item.additional_servings).dup
    sizes.unshift({ "name" => item.serving_name, "grams" => item.serving_grams.to_f }) if item.serving_grams
    if (measure = line.measure)
      # A recipe may still use the original slice after a label change.
      sizes.unshift({ "name" => measure.fetch("serving_name"), "grams" => measure.fetch("serving_grams") })
    end
    return {} if sizes.empty?

    { "serving_sizes" => sizes.uniq { |size| size.fetch("name") }, "measure" => measure }.compact
  end

  def self.adjust(row, selection)
    size = Array(row["serving_sizes"]).find { |option| option.fetch("name") == selection.fetch(:name) }
    raise ActionController::ParameterMissing, :serving_name unless size

    count = selection.fetch(:count)
    grams = size.fetch("grams").to_d * count
    unless grams <= RecipeItem::MAX_GRAMS && grams == grams.round(2)
      raise ActionController::ParameterMissing, :ingredient_servings
    end

    measure = { "serving_name" => size.fetch("name"), "serving_grams" => size.fetch("grams"), "servings" => count.to_f }
    row.merge("grams" => grams.to_s, "measure" => measure)
  end

  def self.version(row)
    return unless row["serving_sizes"]

    sizes = row.fetch("serving_sizes").map { |size| [ size.fetch("name"), size.fetch("grams").to_d.to_s ] }
    [ sizes, row.dig("measure", "serving_name") ]
  end
end
