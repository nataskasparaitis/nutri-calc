# frozen_string_literal: true

class Search::Phrase
  def self.too_long?(term)
    term.length > 255 || term.split.length > 24
  end

  def initialize(term)
    @text = normalize(term).presence || term
    @words = @text.split.uniq
    @patterns = @words.index_with { |word| pattern(word) }
    @phrase = /\b#{@patterns.values.join(" *")}\b/
    @fuzzy = @words.grep(/\A\p{L}{4,64}\z/).index_with { |word| Search::Similarity.new(word) }
    @whole = @patterns.transform_values { |pattern| /\b#{pattern}\b/ }
    @forms = Search::Lithuanian::FORMS.slice(*@fuzzy.keys)
    @forms.each do |word, forms|
      @patterns[word] = Regexp.union(@patterns.fetch(word), forms)
    end
  end

  # Narrow candidates in MySQL before comparing words in Ruby. One edit leaves
  # at least one half untouched, except for a swap at the split itself.
  def candidates(column)
    word = @words.max_by(&:length)
    parts = @fuzzy.key?(word) ? fragments(word) : [ word ]
    parts.uniq.map { |part| column.matches(Sanitize::SearchPattern.for(part)) }.reduce(:or)
  end

  # A whole PIK-NIK is more specific than the prefix of Pikniko.
  def rank(value)
    text = normalize(value)
    return 0 if text == @text
    return 10 if @phrase.match?(text)

    missing = @words.reject { |word| text.include?(word) || @patterns.fetch(word).match?(text) }
    return literal_rank(text) if missing.empty?
    return unless missing.all? { |word| @fuzzy.key?(word) }

    fuzzy_rank(text, missing)
  end

  private

  def normalize(text)
    # Fast path for Lithuanian labels. Fold other accents and combining marks too.
    value = Search::Lithuanian.fold(text.downcase)
    value = value.unicode_normalize(:nfd).gsub(/\p{M}/, "") unless value.ascii_only?
    value.gsub!(/(?<=\p{L})\p{Pd}+(?=\p{L})/, " ") if value.match?(/\p{Pd}/)
    value.gsub!(/\blyd(?:ytas|\.)?(?=\s|\z)/, "lyd") if value.include?("lyd")
    value.strip
  end

  def pattern(word)
    source = word.match?(/\A\p{L}+\z/) ? word.chars.join(" *") : Regexp.escape(word)
    Regexp.new(source)
  end

  def literal_rank(text)
    return 20 if @words.length > 1 && @whole.values.all? { |part| part.match?(text) }
    return 25 if @forms.any? && @words.all? { |word| @whole.fetch(word).match?(text) || @forms[word]&.match?(text) }

    30
  end

  def fuzzy_rank(text, missing)
    scores = missing.map { |word| @fuzzy.fetch(word).best(text) }
    return if scores.include?(0)

    40 + ((1 - scores.min) * 10).round
  end

  def fragments(word)
    return [ word[0, 3], word[3...-3], word.last(3) ] if word.length >= 8

    middle = word.length / 2
    swapped = word.dup
    swapped[middle - 1, 2] = swapped[middle - 1, 2].reverse
    # A hyphen can sit exactly at the swapped pair (pinkik for PIK-NIK).
    [ word[0...middle], word[middle..], word.length >= 5 ? swapped[middle..] : swapped ]
  end
end
