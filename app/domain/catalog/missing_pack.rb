# frozen_string_literal: true

# Missing dimensions are common on items sold by weight. A shop's reference
# price per kilogram cannot establish the net weight of an individual package.
class Catalog::MissingPack
  SHOPS = %w[barbora rimi lastmile].freeze
  VARIABLE = %r{[/~≈×*]|sveriam|vidut|apytik|per kg|už kg|\bapie\b|\d\s*[-–x]\s*\d|\d\s*(?:kg|g|l|ml|vnt)\b}i
  DRAINED = /nusaus|be skys|sūryme|aliejuje|sultyse|marin|konserv|\bkon[s]?\.|drained|sirup|alyvuog|mocarel|mozzarell|silkių|raugint/i

  def self.call(apply:)
    scope = Item.active.where(package_weight_grams: nil, package_volume_ml: nil)
      .where(id: StoreItem.select(:item_id))
    scope = scope.preload(store_items: :store) unless apply
    scope.find_each.filter_map { |item| new(item).recover(apply) }
  end

  def initialize(item)
    @item = item
  end

  def recover(apply)
    Item.transaction do
      listings = apply ? @item.store_items.preload(:store).order(:id).lock.to_a : @item.store_items.to_a
      @item.lock! if apply
      next unless @item.deleted_at.nil? && @item.package_attributes.except(:package_count).empty?
      next unless listings.any? && listings.all? { |listing| SHOPS.include?(listing.store.source) }

      fields = read(@item.name)
      next unless fields && listings.all? { |listing| agrees?(listing, fields) }

      if apply
        @item.update!(fields)
        listings.each { |listing| listing.update!(fields) }
      end
      fields.merge(id: @item.id, name: @item.name)
    end
  end

  private

  def agrees?(listing, fields)
    listing.package_attributes.all? { |key, amount| fields[key] == amount } &&
      read(listing.original_name) == fields
  end

  def read(name)
    match = Retail::ProductKey::PACK.match(name.squish)
    return unless match && match.pre_match.match?(/[\s,]\z/) && !VARIABLE.match?(match.pre_match)
    return if DRAINED.match?(match.pre_match)

    pack = Retail::Quantity.parse(match[0])
    size = pack[:package_weight_grams] || pack[:package_volume_ml]
    return unless size && pack.values.all? { |v| v.positive? && v < 10_000_000 && v.round(2) == v }
    return if [ 100, 1000 ].include?(pack[:package_weight_grams]) && !pack[:package_count]
    return if @item.package_count && @item.package_count != pack[:package_count]

    pack
  end
end
