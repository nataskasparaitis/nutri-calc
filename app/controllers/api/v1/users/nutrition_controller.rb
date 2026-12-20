# frozen_string_literal: true

class Api::V1::Users::NutritionController < Api::V1::Users::PrivateController
  def daily
    day = Users::Nutrition::Daily.for(user: Current.user, date: calendar_date(:date))
    render json: day.merge(code: Api::ResponseCodes::OK)
  end
end
