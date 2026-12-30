# frozen_string_literal: true

# Save each amount in the unit it was entered in, along with its original label.
# The mass of a liquid can only be derived from the same package's net weight.
class Nutrition::RecipeBatch
  class Changed < StandardError; end

  attr_reader :data

  def self.capture(recipe)
    ingredients = recipe.recipe_items.includes(:item).order(:id).map do |line|
      item = line.item
      row = { "item_id" => line.item_id, "name" => item.name, "estimate" => item.nutrition_estimate }.compact
      if line.millilitres
        label = Nutrition::Calculate.volume(item).fetch(:totals)
        ratio = item.package_weight_grams / item.package_volume_ml if item.package_weight_grams && item.package_volume_ml
        row.merge("millilitres" => line.millilitres.to_s, "grams_per_ml" => ratio&.to_s,
          "per_100ml" => label.transform_values { |v| v&.to_s })
      else
        label = Nutrition::Calculate.for(source: item).fetch(:totals)
        row.merge(Nutrition::IngredientServings.capture(line)).merge(
          "grams" => line.grams.to_s, "per_100g" => label.transform_values { |v| v&.to_s },
          "volume_label" => unconverted_label(item, label)).compact
      end
    end
    new("ingredients" => ingredients, "cooked_weight_grams" => recipe.cooked_weight_grams&.to_s)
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

  def initialize(data)
    @data = data
    @rows = data.fetch("ingredients")
    @cooked = data["cooked_weight_grams"]&.to_d
  end

  def used_ingredients
    @used_ingredients ||= @rows.reject { |row| amount(row).zero? }
  end

  def weight
    return @cooked if @cooked
    return if used_ingredients.any? { |row| row["millilitres"] && !row["grams_per_ml"] }

    used_ingredients.sum { |row| (amount(row) * (row["grams_per_ml"] || 1).to_d).round(2) }
  end

  def basis
    totals = Nutrition::Calculate::NUTRIENTS.index_with { 0.to_d if used_ingredients.any? }
    used_ingredients.each do |row|
      (row["per_100g"] || row.fetch("per_100ml")).each do |key, value|
        totals[key] = totals[key] && value && totals[key] + value.to_d * amount(row) / 100
      end
    end
    { weight: weight, totals: totals }
  end

  def details
    ingredients = @rows.map do |row|
      if row["millilitres"]
        row.merge("millilitres" => amount(row).to_f, "grams_per_ml" => row["grams_per_ml"]&.to_f,
          "per_100ml" => row["per_100ml"].transform_values { |n| n&.to_f })
      else
        row.merge("grams" => amount(row).to_f, "per_100g" => row["per_100g"].transform_values { |n| n&.to_f })
      end
    end
    { version: version, ingredients: ingredients, cooked_weight_grams: @cooked&.to_f }
  end

  def adjusted(changes)
    raise Changed unless changes.fetch(:version) == version

    grams = changes.fetch(:amounts).dup
    volumes = changes.fetch(:volumes, {}).dup
    servings = changes.fetch(:servings, {}).dup
    rows = @rows.map do |row|
      id = row.fetch("item_id")
      if (selection = servings.delete(id))
        next Nutrition::IngredientServings.adjust(row, selection)
      end

      key, amounts = row["millilitres"] ? [ "millilitres", volumes ] : [ "grams", grams ]
      next row unless amounts.key?(id)

      row.except("measure").merge(key => amounts.delete(id).to_d.to_s)
    end
    raise ActionController::ParameterMissing, :ingredient_servings if servings.any?
    raise ActionController::ParameterMissing, :ingredient_millilitres if volumes.any?
    raise ActionController::ParameterMissing, :ingredient_grams if grams.any? || rows.all? { |row| amount(row).zero? }

    cooked = changes.fetch(:cooked, @cooked)
    self.class.new("ingredients" => rows, "cooked_weight_grams" => cooked&.to_s)
  end

  private

  def amount(row)
    (row["grams"] || row.fetch("millilitres")).to_d
  end

  def version
    # Preserve the digest of historical gram snapshots.
    values = @rows.map do |row|
      if row["millilitres"]
        next [ row["item_id"], row["name"], "ml", row["millilitres"], row["per_100ml"].sort, row["grams_per_ml"] ]
      end

      label = row["volume_label"]
      volume = [ label["per_100ml"].sort, label["package_weight_grams"], label["package_volume_ml"] ] if label
      [ row["item_id"], row["name"], row["grams"], row["per_100g"].sort, row["estimate"]&.sort, volume,
        Nutrition::IngredientServings.version(row) ].compact
    end
    Digest::SHA256.hexdigest([ data["cooked_weight_grams"], values ].to_json)
  end
end
