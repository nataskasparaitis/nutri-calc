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
    return unless attributes.key?(:servings)

    source = entry.item || entry.recipe
    if attributes.key?(:grams) || !source&.serving_grams
      raise ActionController::ParameterMissing, :servings
    end

    entry.grams = source.serving_grams * attributes.fetch(:servings)
  end
end
