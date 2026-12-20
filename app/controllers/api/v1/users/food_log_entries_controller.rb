# frozen_string_literal: true

class Api::V1::Users::FoodLogEntriesController < ApplicationController
  include FoodParameters

  def update
    entry = Users::FoodLogEntries::Update.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      id: params.expect(:id),
      attributes: entry_attributes.presence || raise(ActionController::ParameterMissing, :food_log_entry)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      food_log_entry: Users::FoodLogEntries::Serialize.for(entry: entry)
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
      food_log_entry: Users::FoodLogEntries::Serialize.for(entry: entry)
    }
  end

  def index
    result = Users::FoodLogEntries::Index.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page],
      eaten_on: params.key?(:eaten_on) ? filter_date : nil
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
      food_log_entry: Users::FoodLogEntries::Serialize.for(entry: entry)
    }, status: :created
  end

  private

  def entry_attributes
    attributes = {}
    attributes[:grams] = params.expect(:grams) if params.key?(:grams)
    attributes[:eaten_on] = filter_date if params.key?(:eaten_on)
    %i[item_id recipe_id].each do |key|
      next unless params.key?(key)

      attributes[key] = params[key].nil? ? nil : food_id(key)
    end
    attributes
  end

  def filter_date
    value = params.expect(:eaten_on).to_s
    raise ActionController::ParameterMissing, :eaten_on unless value.match?(/\A[1-9]\d{3}-\d{2}-\d{2}\z/)

    Date.iso8601(value)
  rescue Date::Error
    raise ActionController::ParameterMissing, :eaten_on
  end
end
