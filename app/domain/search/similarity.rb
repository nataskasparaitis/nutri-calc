# frozen_string_literal: true

require "did_you_mean/levenshtein"

# Compare distinct words once per query, even when thousands of labels share them.
class Search::Similarity
  def initialize(word)
    @word = word
    @grams = trigrams(word)
    @limit = word.length >= 8 ? 2 : 1
    @tokens = /\b\p{L}{#{word.size - @limit},#{word.size + @limit}}\b/
    @scores = {}
  end

  def best(text)
    tokens = text.scan(@tokens)
    # A typo can affect either half of a joined brand (piknki for PIK-NIK).
    if @word.length >= 5
      text.scan(/\b(?=(\p{L}{2,}) +(\p{L}{2,})\b)/) do |left, right|
        tokens << left + right if (left.length + right.length - @word.length).abs <= @limit
      end
    end
    tokens.map { |token| score(token) }.max || 0
  end

  private

  def score(token)
    @scores.fetch(token) { @scores[token] = compare(token) }
  end

  def compare(token)
    # A single swap can remove every internal trigram in a short word (cloa/cola).
    return 0.95 if transposition?(token)

    grams = trigrams(token)
    dice = 2.0 * (@grams & grams).length / (@grams.length + grams.length)
    return 0 if dice < 0.4 || DidYouMean::Levenshtein.distance(@word, token) > @limit

    dice
  end

  def transposition?(token)
    return false unless @word.length == token.length

    first = @word.length.times.find { |i| @word[i] != token[i] }
    first && token == @word.dup.tap { |s| s[first, 2] = s[first, 2].reverse }
  end

  def trigrams(word)
    "  #{word}  ".scan(/(?=(...))/).flatten.uniq
  end
end
