# frozen_string_literal: true

# Require the complete product wording, including brand, flavour and percentage.
# Only the final single-pack measurement may differ.
class Catalog::OtherPack
  SIZE = /[,\s]+(\d+(?:[.,]\d+)?\s*(kg|g|ml|l))\.?\z/i

  def self.parse(name)
    match = SIZE.match(name)
    return unless match

    title = match.pre_match.downcase.squish
    return if title.scan(/\p{L}{2,}/).size < 2 || title.match?(/[\d\s][x×*]\z|[\/-]\z|\d\s*(?:kg|g|ml|l)\b/i)

    [ title, Retail::Quantity.parse(match[1]) ]
  end

  def self.compatible?(item, other)
    return false if other.nutrition_estimate

    target = parse(item.name)
    source = parse(other.name)
    return false unless target && source && target.first == source.first
    return false if item.gtin && other.gtin && item.gtin != other.gtin

    field, amount = source.last.first
    return false unless target.last.key?(field) && target.last[field].positive? && target.last[field] != amount
    return false unless item.package_attributes.all? { |key, value| target.last[key] == value }
    return false unless other.package_attributes == source.last && amount.positive?

    panel = field == :package_weight_grams ? Item::NUTRIENTS : Item::VOLUME_NUTRIENTS
    other.slice(*panel).values.none?(&:nil?) &&
      Item::LABEL_FIELDS.all? { |key| item[key].nil? || item[key] == other[key] }
  end

  def self.suggest(apply: false)
    groups = Hash.new { |hash, key| hash[key] = [] }
    Item.active.where(id: StoreItem.select(:item_id)).find_each do |food|
      parsed = parse(food.name)
      groups[parsed.first] << food if parsed
    end

    groups.values.flat_map do |group|
      sources, targets = group.partition { |food| food.slice(*Item::LABEL_FIELDS).compact.size == 5 }
      targets.filter_map do |item|
        donors = sources.select { |other| compatible?(item, other) }
        next unless donors.map { |d| d.slice(*Item::LABEL_FIELDS) }.uniq.one?

        propose(item, donors.first, apply)
      end
    end
  end

  def self.propose(item, donor, apply)
    Item.transaction do
      pair = Item.active.where(id: [ item.id, donor.id ]).order(:id).lock(apply).index_by(&:id)
      next unless pair.size == 2 && compatible?(pair[item.id], pair[donor.id])

      source = pair.fetch(donor.id)
      result = Catalog::NutritionFill.new(pair.fetch(item.id), source: "catalog",
        name: source.name, url: "/foods/#{source.id}", nutrients: source.slice(*Item::LABEL_FIELDS).symbolize_keys)
        .call(dry_run: !apply, reason: "different_pack")
      { id: item.id, name: item.name, source: source.name, outcome: result }
    end
  end
end
