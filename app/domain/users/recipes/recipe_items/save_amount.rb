# frozen_string_literal: true

class Users::Recipes::RecipeItems::SaveAmount
  include Interactor::Initializer

  initialize_with_keyword_params :line, :amount

  def run
    if amount.key?(:servings)
      assign_servings
    else
      line.assign_attributes(grams: amount[:grams], millilitres: amount[:millilitres], measure: nil)
    end
    line.save!
    line
  end

  private

  def assign_servings
    # The displayed weight is a precondition. Calculate grams from the catalog.
    weight = line.item&.serving_weight(amount.fetch(:serving_name))
    unless weight && weight == amount.fetch(:serving_grams)
      line.errors.add(:base, "That serving has changed. Reload the recipe and choose a measure again.")
      raise ActiveRecord::RecordInvalid, line
    end

    count = amount.fetch(:servings)
    line.grams = count * weight
    line.millilitres = nil
    line.measure = { serving_name: amount.fetch(:serving_name), serving_grams: weight.to_f, servings: count.to_f }
  end
end
