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
    # Check both the displayed unit and size against the current catalog.
    size = line.item&.serving_amount(amount.fetch(:serving_name))
    unless size && size == amount[line.item.serving_key]
      line.errors.add(:base, "That serving has changed. Reload the recipe and choose a measure again.")
      raise ActiveRecord::RecordInvalid, line
    end

    count = amount.fetch(:servings)
    line.grams = line.millilitres = nil
    line[line.item.serving_unit] = count * size
    line.measure = { serving_name: amount.fetch(:serving_name), line.item.serving_key => size.to_f, servings: count.to_f }
  end
end
