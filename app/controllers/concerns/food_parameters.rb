# frozen_string_literal: true

module FoodParameters
  private

  # Resolve the current page with a single bounded membership query.
  def food_ids(key)
    ids = params.expect(key).to_s
    raise ActionController::ParameterMissing, key unless ids.match?(/\A[1-9]\d{0,18}(?:,[1-9]\d{0,18}){0,99}\z/)

    ids.split(",")
  end

  def calendar_date(key)
    value = params.expect(key).to_s
    raise ActionController::ParameterMissing, key unless value.match?(/\A[1-9]\d{3}-\d{2}-\d{2}\z/)

    Date.iso8601(value)
  rescue Date::Error
    raise ActionController::ParameterMissing, key
  end

  def serving_attributes
    if params.key?(:serving_grams) && params.key?(:serving_name) && params[:serving_name].nil? && params[:serving_grams].nil?
      return { serving_name: nil, serving_grams: nil }
    end
    return {} unless params.key?(:serving_grams) || params.key?(:serving_name)

    { serving_name: params.expect(:serving_name).to_s.strip, serving_grams: positive_amount(:serving_grams) }
  end

  def positive_amount(key, source = params)
    value = source.expect(key).to_s
    raise ActionController::ParameterMissing, key unless value.match?(/\A\d{1,5}(?:\.\d{1,2})?\z/) && value.to_d.positive?

    value.to_d
  end

  # Reject values that Active Record would silently truncate, such as "12abc" or 1.5.
  def food_id(key)
    value = params.expect(key).to_s
    raise ActionController::ParameterMissing, key unless value.match?(/\A[1-9]\d{0,18}\z/) && value.to_i <= 2**63 - 1

    value.to_i
  end
end
