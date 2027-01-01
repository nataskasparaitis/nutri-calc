# frozen_string_literal: true

class Users::FoodLogEntries::Assign
  include Interactor::Initializer

  initialize_with_keyword_params :entry, :attributes

  def run
    amounts = attributes.keys & %i[grams millilitres portions batch_fraction servings]
    raise ActionController::ParameterMissing, :amount if amounts.many?

    if amounts.any?
      entry.grams = entry.millilitres = entry.batch_fraction = entry.portions = nil
    end
    entry.assign_attributes(attributes.slice(:item_id, :recipe_id, :grams, :millilitres, :portions, :batch_fraction, :meal, :eaten_on))
    return unless amounts.any? || attributes.keys.intersect?(%i[item_id recipe_id adjustment])

    entry.portion_measure = measure
    entry.portion_measure.delete("servings") if amounts.any?
    return unless attributes.key?(:servings)

    select_serving(attributes[:serving_name]) if attributes.key?(:serving_name)
    volume = entry.portion_measure["serving_millilitres"]
    size = volume || entry.portion_measure["serving_grams"]
    raise ActionController::ParameterMissing, :servings unless size

    amount = size.to_d * attributes.fetch(:servings)
    entry.grams = volume ? nil : amount
    entry.millilitres = amount if volume
    entry.portion_measure["servings"] = attributes.fetch(:servings).to_f
  end

  private

  def select_serving(name)
    current = entry.portion_measure
    return if current["serving_name"] == name

    size = Array(current["serving_sizes"]).find { |row| row.fetch("name") == name }
    raise ActionController::ParameterMissing, :serving_name unless size

    unit = current.key?("serving_millilitres") ? "millilitres" : "grams"
    current.merge!("serving_name" => name, "serving_#{unit}" => size.fetch(unit))
  end

  def measure
    unless entry.will_save_change_to_item_id? || entry.will_save_change_to_recipe_id?
      saved = entry.nutrition_snapshot&.fetch("measure", nil)
      return saved.dup if saved
    end

    source = entry.item || entry.recipe
    (source&.serving_attributes || {}).merge(entry.item&.package_attributes || {}).stringify_keys
  end
end
