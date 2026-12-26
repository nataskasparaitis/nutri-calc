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
    %i[ingredient_grams cooked_weight_grams batch_version].any? { |key| params.key?(key) }
  end

  def adjustment
    weights = params[:ingredient_grams]
    unless weights.is_a?(ActionController::Parameters) && weights.present?
      raise ActionController::ParameterMissing, :ingredient_grams
    end

    amounts = {}
    weights.each_pair do |key, value|
      unless key.match?(/\A[1-9]\d{0,18}\z/) && value.to_s.match?(/\A\d{1,5}(?:\.\d{1,2})?\z/)
        raise ActionController::ParameterMissing, :ingredient_grams
      end

      amounts[key.to_i] = value.to_s.to_d
    end
    result = { amounts: amounts, version: params.expect(:batch_version) }
    result[:cooked] = positive_amount(:cooked_weight_grams) if params.key?(:cooked_weight_grams)
    result
  end
end
