# frozen_string_literal: true

class Nutrition::Calculate
  include Interactor::Initializer

  NUTRIENTS = %w[calories fat carbohydrate fiber protein salt].freeze

  initialize_with_keyword_params :source

  def self.volume(item)
    { weight: 100, totals: NUTRIENTS.index_with { |name| item.public_send("#{name}_per_100ml") } }
  end

  def run
    return { weight: 100, totals: item_values(source) } if source.is_a?(Item)

    ingredients = source.recipe_items.includes(:item).to_a
    totals = NUTRIENTS.index_with { 0.to_d if ingredients.any? }
    ingredients.each do |ingredient|
      item_values(ingredient.item).each do |key, amount|
        totals[key] = totals[key] && amount && totals[key] + amount * ingredient.grams / 100
      end
    end

    { weight: source.cooked_weight_grams || ingredients.sum(&:grams), totals: totals }
  end

  def self.portion(basis, grams)
    return if basis.fetch(:weight).zero?

    basis.fetch(:totals).transform_values { |value| value && value * grams / basis.fetch(:weight) }
  end

  def self.numbers(values)
    values.transform_values { |amount| amount && amount.round(2).to_f }
  end

  private

  def item_values(item)
    if item.volume_label? && item.package_weight_grams && item.package_volume_ml
      return self.class.portion(self.class.volume(item), item.package_volume_ml * 100 / item.package_weight_grams)
    end

    NUTRIENTS.index_with { |name| item.public_send("#{name}_per_100g") }
  end
end
