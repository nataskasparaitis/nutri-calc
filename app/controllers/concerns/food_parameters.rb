# frozen_string_literal: true

module FoodParameters
  private

  # Reject values that Active Record would silently truncate, such as "12abc" or 1.5.
  def food_id(key)
    value = params.expect(key).to_s
    raise ActionController::ParameterMissing, key unless value.match?(/\A[1-9]\d{0,18}\z/) && value.to_i <= 2**63 - 1

    value.to_i
  end
end
