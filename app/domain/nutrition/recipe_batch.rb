# frozen_string_literal: true

# Keep the label values used for a particular meal, even when a recipe or
# catalog item is later changed. Only amounts can come from the client.
class Nutrition::RecipeBatch
  class Changed < StandardError; end

  attr_reader :data

  def self.capture(recipe)
    ingredients = recipe.recipe_items.includes(:item).order(:id).map do |line|
      label = Nutrition::Calculate.for(source: line.item).fetch(:totals)
      { "item_id" => line.item_id, "name" => line.item.name, "grams" => line.grams.to_s,
        "per_100g" => label.transform_values { |v| v&.to_s }, "estimate" => line.item.nutrition_estimate,
        "volume_label" => unconverted_label(line.item, label) }.compact
    end
    new("ingredients" => ingredients, "cooked_weight_grams" => recipe.cooked_weight_grams&.to_s)
  end

  # The recipe uses grams. Keep the original label when its values cannot be
  # converted so saved entries can explain the gap even after a catalog edit.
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
    @used_ingredients ||= @rows.reject { |row| row["grams"].to_d.zero? }
  end

  def weight
    @cooked || used_ingredients.sum { |row| row["grams"].to_d }
  end

  def basis
    used = used_ingredients
    totals = Nutrition::Calculate::NUTRIENTS.index_with { 0.to_d if used.any? }
    used.each do |row|
      grams = row["grams"].to_d
      row.fetch("per_100g").each do |key, amount|
        totals[key] = totals[key] && amount && totals[key] + amount.to_d * grams / 100
      end
    end
    { weight: weight, totals: totals }
  end

  def details
    ingredients = @rows.map do |row|
      row.merge("grams" => row["grams"].to_f, "per_100g" => row["per_100g"].transform_values { |n| n&.to_f })
    end
    { version: version, ingredients: ingredients, cooked_weight_grams: @cooked&.to_f }
  end

  def adjusted(changes)
    raise Changed unless changes.fetch(:version) == version

    amounts = changes.fetch(:amounts)
    raise ActionController::ParameterMissing, :ingredient_grams unless (amounts.keys - @rows.pluck("item_id")).empty?

    rows = @rows.map do |row|
      row.merge("grams" => amounts.fetch(row["item_id"], row["grams"]).to_d.to_s)
    end
    raise ActionController::ParameterMissing, :ingredient_grams if rows.all? { |row| row["grams"].to_d.zero? }

    cooked = changes.fetch(:cooked, @cooked)
    self.class.new("ingredients" => rows, "cooked_weight_grams" => cooked&.to_s)
  end

  private

  def version
    # MySQL can reorder JSON object keys on round trip.
    values = @rows.map do |row|
      label = row["volume_label"]
      volume = [ label["per_100ml"].sort, label["package_weight_grams"], label["package_volume_ml"] ] if label
      [ row["item_id"], row["name"], row["grams"], row["per_100g"].sort, row["estimate"]&.sort, volume ].compact
    end
    Digest::SHA256.hexdigest([ data["cooked_weight_grams"], values ].to_json)
  end
end
