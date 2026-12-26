# frozen_string_literal: true

class Api::V1::Users::FoodLogEntriesController < ApplicationController
  include FoodParameters

  rescue_from Nutrition::RecipeBatch::Changed do
    render json: { code: Api::ResponseCodes::VALIDATION_ERROR, message: "Ingredients changed. Reload this page before adjusting them." },
      status: :conflict
  end

  def duplicate
    copy_entries(id: params.expect(:id), from: nil)
  end

  def copy_day
    copy_entries(id: nil, from: calendar_date(:from))
  end

  def update
    entry = Users::FoodLogEntries::Update.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      id: params.expect(:id),
      attributes: entry_attributes.presence || raise(ActionController::ParameterMissing, :food_log_entry)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      food_log_entry: entry_details(entry)
    }
  end

  def destroy
    Users::FoodLogEntries::Destroy.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      id: params.expect(:id)
    )

    head :no_content
  end

  def show
    entry = Users::FoodLogEntries::Show.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      id: params.expect(:id)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      food_log_entry: entry_details(entry)
    }
  end

  def index
    result = Users::FoodLogEntries::Index.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page],
      eaten_on: params.key?(:eaten_on) ? calendar_date(:eaten_on) : nil
    )

    render json: {
      code: Api::ResponseCodes::OK,
      food_log_entries: result[:food_log_entries],
      pagination: result[:pagination]
    }
  end

  def create
    entry = Users::FoodLogEntries::Create.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      attributes: entry_attributes
    )

    render json: {
      code: Api::ResponseCodes::OK,
      food_log_entry: entry_details(entry)
    }, status: :created
  end

  private

  def copy_entries(id:, from:)
    ids = Users::FoodLogEntries::Copy.for(
      user: Current.user, user_id: params.expect(:user_id), id: id, from: from,
      to: calendar_date(:to), key: request.headers["Idempotency-Key"].to_s
    )
    render json: { code: Api::ResponseCodes::OK, entry_ids: ids }, status: :created
  end

  def entry_details(entry)
    result = Users::FoodLogEntries::Serialize.for(entry: entry)
    batch = entry.nutrition_snapshot["batch"]
    result[:batch] = Nutrition::RecipeBatch.new(batch).details if batch
    result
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

  def entry_attributes
    attributes = {}
    if %i[ingredient_grams cooked_weight_grams batch_version].any? { |key| params.key?(key) }
      attributes[:adjustment] = adjustment
    end
    if params.key?(:meal)
      attributes[:meal] = params[:meal].nil? ? nil : params.expect(:meal)
    end
    attributes[:servings] = positive_amount(:servings) if params.key?(:servings)
    attributes[:millilitres] = positive_amount(:millilitres) if params.key?(:millilitres)
    attributes[:grams] = params.expect(:grams) if params.key?(:grams)
    attributes[:eaten_on] = calendar_date(:eaten_on) if params.key?(:eaten_on)
    %i[item_id recipe_id].each do |key|
      next unless params.key?(key)

      attributes[key] = params[key].nil? ? nil : food_id(key)
    end
    attributes
  end
end
