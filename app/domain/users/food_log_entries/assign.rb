# frozen_string_literal: true

class Users::FoodLogEntries::Assign
  include Interactor::Initializer

  initialize_with_keyword_params :entry, :attributes

  def run
    entry.assign_attributes(attributes.slice(:item_id, :recipe_id, :grams, :meal, :eaten_on))
    return unless attributes.key?(:servings)

    source = entry.item || entry.recipe
    if attributes.key?(:grams) || !source&.serving_grams
      raise ActionController::ParameterMissing, :servings
    end

    entry.grams = source.serving_grams * attributes.fetch(:servings)
  end
end
