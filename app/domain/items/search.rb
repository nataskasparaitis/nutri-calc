# frozen_string_literal: true

class Items::Search
  # Treat explicit sizes as constraints. A bare number can also be part of a name.
  SIZE = /(?:\A| )(\d{1,7}(?:[.,]\d{1,5})?) *(kg|ml|g|l)(?= |\z)/i
  NUMBER = /(?:\A| )(\d{2,6}|\d{1,4}[.,]\d{1,5})\z/

  def initialize(term)
    @term = term.downcase
  end

  def call
    return Item.active.where(gtin: @term.rjust(14, "0")) if Items::Barcode.valid?(@term)
    return Item.none if @term.length > 255 || @term.split.size > 24

    if (size = SIZE.match(@term))
      amount = size[1].tr(",", ".").to_d
      unit = size[2]
      amount *= 1000 if %w[kg l].include?(unit)
      field = unit.end_with?("g") ? :package_weight_grams : :package_volume_ml
      return names(Item.active.where(field => amount), @term.sub(SIZE, " ").squish)
    end

    if (number = NUMBER.match(@term))
      # Bare decimals are litres or kilograms. Integers remain ml or grams.
      value = number[1].tr(",", ".").to_d
      decimal = number[1].match?(/[.,]/)
      value *= 1000 if decimal
      sized = Item.active.where(package_volume_ml: value).or(Item.active.where(package_weight_grams: value))
      text = @term.sub(NUMBER, "").strip
      ranked = if decimal
        # Shop aliases may use either decimal separator, even without a structured pack.
        keywords(Item.active, @term.sub(NUMBER) { |tail| tail.tr(".", ",") })
          .or(keywords(Item.active, @term.sub(NUMBER) { |tail| tail.tr(",", ".") }).except(:order))
      else
        keywords(Item.active, @term)
      end
      by_size = text.empty? ? sized : keywords(sized, text)
      return ranked.or(by_size.except(:order))
    end

    names(Item.active, @term)
  end

  private

  def names(scope, text)
    return scope if text.empty?
    matches = keywords(scope, text)
    return matches unless text.match?(/\A[\p{L} ]{4,64}\z/) && !matches.exists?

    Items::SimilarNames.new(text).call(scope)
  end

  def keywords(scope, text)
    title = scope
    shops = StoreItem.all
    text.split.uniq.each do |word|
      token = word.sub(/\Alyd(?:ytas|\.)\z/, "lyd")
      pattern = Sanitize::SearchPattern.for(token)
      title = title.where("items.name LIKE ?", pattern)
      shops = shops.where("store_items.original_name LIKE ?", pattern)
    end
    name = Item.arel_table[:name]
    priority = Arel::Nodes::Case.new.when(name.eq(text)).then(0)
      .when(name.matches(Sanitize::SearchPattern.for(text))).then(1).else(2)
    title.or(scope.where(id: shops.select(:item_id))).order(priority)
  end
end
