# frozen_string_literal: true

class Users::Nutrition::Report
  include Interactor::Initializer

  initialize_with_keyword_params :user, :dates

  def run
    days = dates.index_with do
      { totals: ::Nutrition::Calculate::NUTRIENTS.index_with { 0.to_d }, unknown_entries: 0 }
    end
    user.food_log_entries.where(eaten_on: dates).select(:id, :grams, :nutrition_snapshot, :eaten_on).find_each do |entry|
      day = days.fetch(entry.eaten_on)
      values = entry.nutrition
      if values
        values.compact.each { |key, amount| day[:totals][key] += amount }
      else
        day[:unknown_entries] += 1
      end
    end
    days
  end
end
