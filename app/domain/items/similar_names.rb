# frozen_string_literal: true

# Only run on a miss. SQL narrows candidates before comparing individual words.
class Items::SimilarNames
  def initialize(text)
    @words = normalize(text).split.uniq
  end

  def call(scope)
    longest = @words.max_by(&:length)
    return scope.none if longest.length < 4

    halves = [ longest[0, longest.length / 2], longest[longest.length / 2..] ]
    # A swap across the split (cl|oa) can break both fragments.
    middle = longest.length / 2 - 1
    halves << longest.dup.tap { |s| s[middle, 2] = s[middle, 2].reverse }
    names = candidates(scope, :name, halves).pluck(:id, :name)
    aliases = candidates(StoreItem.where(item_id: scope.select(:id)), :original_name, halves)
    scores = {}
    (names + aliases.pluck(:item_id, :original_name)).each do |id, name|
      tokens = normalize(name).scan(/\p{L}+/)
      score = @words.sum { |word| tokens.map { |token| similarity(word, token) }.max || 0 }
      scores[id] = score if score >= @words.length - 0.5 && score > scores.fetch(id, 0)
    end
    scope.in_order_of(:id, scores.keys.sort_by { |id| [ -scores[id], id ] })
  end

  private

  def candidates(scope, key, halves)
    column = scope.klass.arel_table[key]
    scope.where(halves.map { |part| column.matches("%#{part}%") }.reduce(:or))
  end

  def normalize(text)
    text.downcase.unicode_normalize(:nfd).gsub(/\p{M}/, "")
  end

  def similarity(word, token)
    return 1 if token.include?(word)
    return 0 if word.length < 4 || (word.length - token.length).abs > 2
    return 0.95 if transposition?(word, token)

    left = trigrams(word)
    right = trigrams(token)
    2.0 * (left & right).length / (left.length + right.length)
  end

  def transposition?(word, token)
    first = word.length.times.find { |i| word[i] != token[i] }
    word.length == token.length && token == word.dup.tap { |s| s[first, 2] = s[first, 2].reverse }
  end

  def trigrams(word)
    "  #{word}  ".scan(/(?=(...))/).flatten.uniq
  end
end
