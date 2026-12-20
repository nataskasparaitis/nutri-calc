# frozen_string_literal: true

class Api::V1::Users::NutritionController < Api::V1::Users::PrivateController
  def summary
    result = Users::Nutrition::Summary.for(days: report)
    render json: result.merge(code: Api::ResponseCodes::OK)
  end

  def history
    history = report.map do |date, day|
      { date: date.iso8601, totals: Nutrition::Calculate.numbers(day[:totals]), unknown_entries: day[:unknown_entries] }
    end
    render json: { code: Api::ResponseCodes::OK, history: history }
  end

  def daily
    day = Users::Nutrition::Daily.for(user: Current.user, date: calendar_date(:date))
    render json: day.merge(code: Api::ResponseCodes::OK)
  end

  private

  def report
    first = calendar_date(:from)
    last = calendar_date(:to)
    raise ActionController::ParameterMissing, :date_range unless (last - first).between?(0, 365)

    Users::Nutrition::Report.for(user: Current.user, dates: first..last)
  end
end
