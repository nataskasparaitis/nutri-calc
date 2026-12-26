# frozen_string_literal: true

class Recipes::Search
  def self.apply(scope, search)
    term = Sanitize::Text.for(search)
    return scope if term.empty?
    return scope.none if ::Search::Phrase.too_long?(term)

    ranking = ::Search::Ranking.new(term)
    ranking.collect(scope)
    ranking.collect(scope, field: :description, secondary: true)
    ranking.apply(scope)
  end
end
