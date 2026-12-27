# frozen_string_literal: true

# Only the full product wording can establish identity. The looser vocabulary
# below helps find review candidates, including inflected Lithuanian nouns.
class Catalog::ProductName
  ABBREVIATIONS = {
    "iv" => "ivairiu", "lyd" => "lydytas", "gaiv" => "gaivusis", "gaz" => "gazuotas",
    "negaz" => "negazuotas", "nealk" => "nealkoholinis", "mineral" => "mineralinis",
    "rieb" => "riebumo", "varsk" => "varskes", "brask" => "braskiu", "aviec" => "avieciu",
    "vynuog" => "vynuogiu", "apels" => "apelsinu", "obuol" => "obuoliu", "ples" => "plesomos",
    "lazdel" => "lazdeles", "svog" => "svogunu", "pomidor" => "pomidoru"
  }.freeze
  REVIEW_WORDS = {
    "sk" => "skonio", "ger" => "gerimas", "nat" => "naturalus", "jog" => "jogurtas",
    "sok" => "sokoladas", "pien" => "pienas", "kiaul" => "kiaulienos", "vist" => "vistienos",
    "raud" => "raudonasis", "balt" => "baltasis", "saus" => "sausas", "svies" => "sviesusis",
    "sv" => "sviezias", "griet" => "grietines", "sald" => "saldytas", "darz" => "darzoviu",
    "ekol" => "ekologiskas", "plesomosios" => "plesomos", "skardineje" => "skardine",
    "butelyje" => "butelis", "cherry" => "vysniu", "lemon" => "citrinu", "strawberry" => "braskiu"
  }.freeze
  FILLERS = %w[su ir is skonis riebumo].freeze
  DESCRIPTORS = %w[gaivusis gazuotas glaistytas raikyta valgomasis valgomieji naturalus
    mineralinis geriamasis geriamoji pusriebe sveriami raikytas fasuotas fasuotos].freeze
  VARIANTS = %w[be zero light diet vegan bio nealkoholinis negazuotas mini decaf free
    laktoze laktozes glitimo skardine butelis pet + braske aviete vysniu citrina apelsinas
    obuolys mango persikas vaniles sokoladas melyne kriause kokosas ananasu].freeze

  attr_reader :words, :pack, :terms, :variants, :numbers, :printed

  def self.display(name)
    # A flyer footnote can be discarded. Removing the multiplier in 4*0,5 l
    # would turn a two-litre pack into a 40.5-litre product.
    name.gsub(/(?<=\d)\s*\*\s*(?=\d)/, " × ").delete("*").squish
  end

  def initialize(name, package)
    text = normalize(self.class.display(name)).squish
    @printed = text if Retail::ProductKey::PACK.match?(text)
    @words, @pack = Retail::ProductKey.for(text, package)
    @numbers = words.grep(/\d|%/)
    @terms = (words - numbers).map do |word|
      token = REVIEW_WORDS.fetch(word, word)
      Search::Lithuanian::BASE_FORMS.fetch(token, token)
    end.uniq.sort - FILLERS - DESCRIPTORS
    @variants = terms & VARIANTS
  end

  def equivalent?(other)
    pack == other.pack && words == other.words
  end

  def specific?
    # Unconsumed measurements can describe a multipack or a drained weight.
    # The confirmed size suffix has already been removed by ProductKey.
    words.grep(/\p{L}{2,}/).uniq.size >= 2 && !(numbers.any? && words.intersect?(%w[kg g ml l vnt]))
  end

  def similarity(other)
    # A store may round a weight or report the drained amount. An identical
    # title with an explicit size can hold that mismatch for review only.
    return :close if pack != other.pack && printed && printed == other.printed
    return unless pack == other.pack && variants == other.variants
    return :exact if equivalent?(other)
    return if numbers != other.numbers && numbers.any? && other.numbers.any?
    return :close if terms == other.terms && terms.size >= 2

    common = terms & other.terms
    return unless common.count { |word| word.length >= 3 } >= 2

    left = unmatched(terms - common, other.terms - common)
    right = unmatched(other.terms - common, terms - common)
    return if left.any? && right.any?
    return :close if left.empty? && right.empty?
    return :extended if common.size >= 3 && (left + right).one?

    :partial
  end

  private

  def normalize(name)
    Search::Lithuanian.fold(name.downcase.unicode_normalize(:nfc))
      .gsub(/&#0?39;|&quot;|&apos;/, " ")
      .gsub(/\b(?:coca[\s\p{Pd}]+cola|pik[\s\p{Pd}]+nik|fuze[\s\p{Pd}]+tea)\b/) { |brand| brand.gsub(/[\s\p{Pd}]/, "") }
      .gsub(/(?<=\d)[.,]0+(?=\s*%)/, "")
      .gsub(/(?<!\d),(?=\d)/, " ")
      .gsub(/\b(\p{L}+)\.(?!\d)/) { |word| ABBREVIATIONS.fetch($1, word) + " " }
  end

  def unmatched(words, alternatives)
    words.reject do |word|
      alternatives.any? do |other|
        word.length >= 3 && other.length >= 3 && (word.start_with?(other) || other.start_with?(word))
      end
    end
  end
end
