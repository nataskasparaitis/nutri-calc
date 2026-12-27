# frozen_string_literal: true

class Api::V1::Users::NutritionGoalsController < Api::V1::Users::PrivateController
  def show
    render json: { code: Api::ResponseCodes::OK, nutrition_goals: Current.user.nutrition_goals || {} }
  end

  def update
    attributes = params.slice(*Nutrition::Calculate::NUTRIENTS)
    goals = attributes.keys.index_with { |key| params.expect(key) }
    Users::NutritionGoals::Replace.for(user: Current.user, goals: goals)
    show
  end

  def destroy
    Current.user.update!(nutrition_goals: nil)
    show
  end
end
