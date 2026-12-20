# frozen_string_literal: true

class Users::Nutrition::Summary
  include Interactor::Initializer

  initialize_with_keyword_params :days

  def run
    totals = ::Nutrition::Calculate::NUTRIENTS.index_with do |name|
      days.values.sum { |day| day[:totals].fetch(name) }
    end
    averages = totals.transform_values { |value| value / days.size }
    {
      days: days.size,
      totals: ::Nutrition::Calculate.numbers(totals),
      daily_averages: ::Nutrition::Calculate.numbers(averages),
      unknown_entries: days.values.sum { |day| day[:unknown_entries] }
    }
  end
end
