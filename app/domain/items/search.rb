# frozen_string_literal: true

class Items::Search
  # Explicit sizes constrain the pack. A bare trailing number can also be part of a name.
  SIZE = /(?:\A| )(\d{1,7}(?:[.,]\d{1,5})?) *(kg|ml|g|l)(?= |\z)/i
  NUMBER = /(?:\A| )(\d{2,6}|\d{1,4}[.,]\d{1,5})\z/

  def self.filter(scope, search)
    term = Sanitize::Text.for(search)
    term.present? ? new(term).call(scope) : scope
  end

  def initialize(term)
    @term = term.downcase
  end

  def call(scope = Item.active)
    return scope.where(gtin: @term.rjust(14, "0")) if Items::Barcode.valid?(@term)
    return scope.none if ::Search::Phrase.too_long?(@term)

    if (size = SIZE.match(@term))
      amount = size[1].tr(",", ".").to_d
      unit = size[2]
      amount *= 1000 if %w[kg l].include?(unit)
      field = unit.end_with?("g") ? :package_weight_grams : :package_volume_ml
      return names(scope.where(field => amount), @term.sub(SIZE, " ").squish)
    end

    number = NUMBER.match(@term)
    return with_number(scope, number[1]) if number

    names(scope, @term)
  end

  private

  def with_number(scope, number)
    value = number.tr(",", ".").to_d
    value *= 1000 if number.match?(/[.,]/)
    sized = scope.where(package_volume_ml: value).or(scope.where(package_weight_grams: value))
    text = @term.sub(NUMBER, "").strip
    literal = containing_number(scope, number)
    return literal.or(sized) if text.empty?

    names(scope, text).merge(sized.or(literal))
  end

  def containing_number(scope, number)
    # NUMBER allows digits and one decimal separator only. Never round a
    # measurement or accept 1500 as part of 15000.
    pattern = "(^|[^0-9])#{number.sub(/[.,]/, '[.,]')}([^0-9]|$)"
    shops = StoreItem.where("original_name REGEXP ?", pattern)
    scope.where("items.name REGEXP ?", pattern).or(scope.where(id: shops.select(:item_id)))
  end

  # Very short fragments can match most of the catalog. Keep these in SQL.
  def short_matches(scope, text)
    pattern = Sanitize::SearchPattern.for(text)
    name = Item.arel_table[:name]
    aliases = StoreItem.where("original_name LIKE ?", pattern)
    priority = Arel::Nodes::Case.new.when(name.eq(text)).then(0).when(name.matches(pattern)).then(1).else(2)
    scope.where(name.matches(pattern)).or(scope.where(id: aliases.select(:item_id))).order(priority)
  end

  def names(scope, text)
    return scope if text.empty?
    return short_matches(scope, text) if text.length <= 2

    ranking = ::Search::Ranking.new(text)
    ranking.collect(scope)
    # Search the labels directly. The final scope enforces active items,
    # category and size without a catalog-wide join on every keystroke.
    ranking.collect(StoreItem.all, field: :original_name, key: :item_id, secondary: true)
    ranking.apply(scope)
  end
end
