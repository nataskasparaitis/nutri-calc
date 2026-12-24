# frozen_string_literal: true

class Users::Nutrition::Summary
  include Interactor::Initializer

  initialize_with_keyword_params :days

  def run
    totals = ::Nutrition::Calculate::NUTRIENTS.index_with do |name|
      days.values.sum { |day| day[:totals].fetch(name) }
    end
    missing = totals.keys.index_with { |name| days.values.sum { |day| day[:missing_counts][name] } }
    averages = totals.keys.index_with { |name| totals[name] / days.size if missing[name].zero? }
    {
      days: days.size,
      missing_counts: missing,
      totals: ::Nutrition::Calculate.numbers(totals),
      daily_averages: ::Nutrition::Calculate.numbers(averages),
      unknown_entries: days.values.sum { |day| day[:unknown_entries] }
    }
  end
end
