# frozen_string_literal: true

# Keep one best match per record. Equal relevance leaves the collection's
# usual order (popularity, recency or name) intact before pagination.
class Search::Ranking
  def initialize(term)
    @query = Search::Phrase.new(term)
    @ranks = {}
    @labels = {}
  end

  def collect(scope, field: :name, key: :id, secondary: false)
    column = scope.arel_table[field]
    scope.where(@query.candidates(column)).pluck(key, field).each do |id, text|
      rank = @labels.fetch(text) { @labels[text] = @query.rank(text) }
      next unless rank

      rank = [ rank, 20 ].max + 1 if secondary
      @ranks[id] = rank if rank < @ranks.fetch(id, Float::INFINITY)
    end
  end

  def apply(scope)
    return scope.none if @ranks.empty?

    matches = scope.where(id: @ranks.keys)
    groups = @ranks.keys.group_by { |id| @ranks.fetch(id) }
    return matches if groups.one?

    priority = Arel::Nodes::Case.new
    groups.each { |rank, ids| priority.when(scope.arel_table[:id].in(ids)).then(rank) }
    matches.order(priority)
  end
end
