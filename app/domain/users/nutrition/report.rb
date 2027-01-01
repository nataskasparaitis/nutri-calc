# frozen_string_literal: true

class Users::Nutrition::Report
  include Interactor::Initializer

  initialize_with_keyword_params :user, :dates

  FIELDS = ::Nutrition::Calculate::NUTRIENTS

  def run
    days = dates.index_with do
      { entry_count: 0, totals: FIELDS.index_with { 0.to_d }, missing_counts: FIELDS.index_with(0), unknown_entries: 0 }
    end
    user.food_log_entries.where(eaten_on: dates).select(:id, :grams, :millilitres, :batch_fraction, :portions, :nutrition_snapshot, :eaten_on).find_each do |entry|
      accumulate(days.fetch(entry.eaten_on), entry.nutrition || {})
    end
    days
  end

  private

  def accumulate(day, values)
    day[:entry_count] += 1
    day[:unknown_entries] += 1 if values.empty? || values.value?(nil)
    FIELDS.each do |name|
      if values[name]
        day[:totals][name] += values[name]
      else
        day[:missing_counts][name] += 1
      end
    end
  end
end
