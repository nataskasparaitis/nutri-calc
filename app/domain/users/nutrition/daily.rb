# frozen_string_literal: true

class Users::Nutrition::Daily
  include Interactor::Initializer

  initialize_with_keyword_params :user, :date

  def run
    day = Users::Nutrition::Report.for(user: user, dates: date..date).fetch(date)
    goals = user.nutrition_goals || {}
    nutrition = day[:totals].to_h do |name, amount|
      target = goals[name]
      remaining = (target.to_d - amount).round(2).to_f if target && day[:missing_counts][name].zero?
      [ name, { consumed: amount.round(2).to_f, goal: target, remaining: remaining } ]
    end
    { date: date.iso8601, nutrition: nutrition, missing_counts: day[:missing_counts], unknown_entries: day[:unknown_entries] }
  end
end
