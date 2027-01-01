# frozen_string_literal: true

class Api::V1::Users::FoodLogEntriesController < ApplicationController
  include FoodParameters
  include RecipeAdjustments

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
    # Portion previews must scale the saved label before rounding, even for retired items.
    result[:basis] = {
      weight: entry.nutrition_snapshot.fetch("weight")&.to_f,
      totals: entry.nutrition_snapshot.fetch("totals").transform_values { |value| value && value.to_f }
    }
    batch = entry.nutrition_snapshot["batch"]
    result[:batch] = Nutrition::RecipeBatch.new(batch).details if batch
    result
  end

  def menu_components
    rows = params.expect(menu_components: [ [ :item_id, :grams, :portions, :millilitres, :ingredient_version ] ])
    raise ActionController::ParameterMissing, :menu_components unless action_name == "create" && rows.size.between?(1, 16)

    rows.map do |row|
      units = %i[grams portions millilitres].select { |key| row.key?(key) }
      id = row.expect(:item_id).to_s
      raise ActionController::ParameterMissing, :menu_components unless units.one? && id.match?(/\A[1-9]\d{0,17}\z/)

      { item_id: id.to_i, units.first => positive_amount(units.first, row), ingredient_version: row[:ingredient_version] }
    end
  end

  def entry_attributes
    attributes = {}
    attributes[:menu_components] = menu_components if params.key?(:menu_components)
    if params.key?(:menu_yield)
      raise ActionController::ParameterMissing, :menu_components unless attributes[:menu_components]

      attributes[:menu_yield] = positive_amount(:menu_yield)
    end
    attributes[:adjustment] = adjustment if adjustment_requested?
    if params.key?(:meal)
      attributes[:meal] = params[:meal].nil? ? nil : params.expect(:meal)
    end
    attributes[:portions] = positive_amount(:portions) if params.key?(:portions)
    attributes[:servings] = positive_amount(:servings) if params.key?(:servings)
    if params.key?(:serving_name)
      raise ActionController::ParameterMissing, :servings unless attributes.key?(:servings)

      attributes[:serving_name] = params.expect(:serving_name)
    end
    attributes[:batch_fraction] = positive_amount(:batch_fraction) if params.key?(:batch_fraction)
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
