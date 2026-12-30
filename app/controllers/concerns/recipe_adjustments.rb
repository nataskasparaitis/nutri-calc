# frozen_string_literal: true

module RecipeAdjustments
  extend ActiveSupport::Concern

  included do
    rescue_from Nutrition::RecipeBatch::Changed do
      render json: { code: Api::ResponseCodes::VALIDATION_ERROR, message: "Ingredients changed. Reload this page before adjusting them." },
        status: :conflict
    end
  end

  private

  def adjustment_requested?
    %i[ingredient_grams ingredient_millilitres ingredient_servings extra_ingredients cooked_weight_grams batch_version].any? { |key| params.key?(key) }
  end

  def adjustment
    grams = params.key?(:ingredient_grams) ? amounts_for(:ingredient_grams) : {}
    volumes = params.key?(:ingredient_millilitres) ? amounts_for(:ingredient_millilitres) : {}
    servings = params.key?(:ingredient_servings) ? amounts_for(:ingredient_servings) : {}
    raise ActionController::ParameterMissing, :ingredient_grams if grams.empty? && volumes.empty? && servings.empty?

    result = { amounts: grams, volumes: volumes, servings: servings, version: params.expect(:batch_version) }
    result[:extras] = amounts_for(:extra_ingredients) if params.key?(:extra_ingredients)
    result[:cooked] = positive_amount(:cooked_weight_grams) if params.key?(:cooked_weight_grams)
    result
  end

  def amounts_for(field)
    weights = params[field]
    unless weights.is_a?(ActionController::Parameters) && weights.present?
      raise ActionController::ParameterMissing, field
    end

    amounts = {}
    weights.each_pair do |key, value|
      raise ActionController::ParameterMissing, field unless key.match?(/\A[1-9]\d{0,18}\z/)

      case field
      when :extra_ingredients
        raise ActionController::ParameterMissing, field unless value.is_a?(String) && value.present?

        amounts[key.to_i] = value
      when :ingredient_servings
        raise ActionController::ParameterMissing, field unless value.is_a?(ActionController::Parameters)

        amounts[key.to_i] = { name: value.expect(:serving_name), count: amount_number(value.expect(:servings), field) }
      else
        amounts[key.to_i] = amount_number(value, field)
      end
    end
    amounts
  end

  def amount_number(value, field)
    raise ActionController::ParameterMissing, field unless value.to_s.match?(/\A\d{1,5}(?:\.\d{1,2})?\z/)

    value.to_s.to_d
  end
end
