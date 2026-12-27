# frozen_string_literal: true

class Users::FoodLogEntries::Assign
  include Interactor::Initializer

  initialize_with_keyword_params :entry, :attributes

  def run
    if attributes.key?(:millilitres)
      raise ActionController::ParameterMissing, :millilitres if attributes.key?(:servings) || attributes.key?(:grams)

      entry.grams = nil
    elsif attributes.key?(:grams) || attributes.key?(:servings)
      entry.millilitres = nil
    end
    entry.assign_attributes(attributes.slice(:item_id, :recipe_id, :grams, :millilitres, :meal, :eaten_on))
    return unless attributes.keys.intersect?(%i[item_id recipe_id grams millilitres servings adjustment])

    entry.portion_measure = measure
    entry.portion_measure.delete("servings") if attributes.key?(:grams) || attributes.key?(:millilitres)
    return unless attributes.key?(:servings)

    weight = entry.portion_measure["serving_grams"]
    raise ActionController::ParameterMissing, :servings if attributes.key?(:grams) || !weight

    entry.grams = weight.to_d * attributes.fetch(:servings)
    entry.portion_measure["servings"] = attributes.fetch(:servings).to_f
  end

  private

  def measure
    unless entry.will_save_change_to_item_id? || entry.will_save_change_to_recipe_id?
      saved = entry.nutrition_snapshot&.fetch("measure", nil)
      return saved.dup if saved
    end

    source = entry.item || entry.recipe
    (source&.serving_attributes || {}).merge(entry.item&.package_attributes || {}).stringify_keys
  end
end
