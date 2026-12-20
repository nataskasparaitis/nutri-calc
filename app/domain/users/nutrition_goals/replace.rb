# frozen_string_literal: true

class Users::NutritionGoals::Replace
  include Interactor::Initializer

  initialize_with_keyword_params :user, :goals

  def run
    raise ActionController::ParameterMissing, :nutrition_goals if goals.empty?

    targets = goals.transform_values do |value|
      raise ActionController::ParameterMissing, :nutrition_goals unless value.to_s.match?(/\A\d{1,5}(?:\.\d{1,2})?\z/)

      value.to_f
    end
    user.update!(nutrition_goals: targets)
  end
end
