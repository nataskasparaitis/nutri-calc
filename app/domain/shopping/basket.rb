# frozen_string_literal: true

class Shopping::Basket
  def initialize(lines, stores, options)
    @stores = stores
    @groups = lines.includes(:item, :alternative_group).group_by { |line| [ line.item_id, line.alternative_group_id ] }
    group_ids = @groups.keys.map(&:last).compact
    @alternatives = Alternative.where(alternative_group_id: group_ids).group_by(&:alternative_group_id)
    ids = @groups.keys.map(&:first).compact + @alternatives.values.flatten.map(&:item_id)
    listings = StoreItem.quotable.where(store: stores, item_id: ids)
    prices = ItemPrice.latest.where(store_item: listings).preload(store_item: :store).order(:store_item_id)
    @listings = prices.map(&:store_item).index_by(&:id)
    @packs = prices.map { |price| Shopping::Pack.new(price, options) }
  end

  def call(split: false)
    quotes = @stores.map do |store|
      packs = @packs.select { |pack| pack.listing.store_id == store.id }
      solve(packs).merge(store: store.details)
    end
    complete, incomplete = quotes.partition { |quote| quote[:total_cents] }
    result = {
      ranked: complete.sort_by { |quote| quote[:total_cents] }, incomplete: incomplete,
      lines: @groups.values.flatten.map { |line| line.slice(:id, :name, :unit, :quantity) },
      excluded_costs: %w[delivery travel]
    }
    result[:split] = split_plan(result[:ranked].first) if split
    result
  end

  private

  def eligible(lines, packs)
    return [] if lines.any?(&:needs_review?)

    first = lines.first
    ids = first.item_id ? [ first.item_id ] : @alternatives.fetch(first.alternative_group_id, []).map(&:item_id)
    packs.select { |pack| ids.include?(pack.listing.item_id) }
  end

  def solve(packs)
    groups = @groups.values.index_with { |lines| eligible(lines, packs) }
    plan = Shopping::Allocation.new.solve(groups)
    plan[:purchases].each do |purchase|
      listing = @listings.fetch(purchase[:listing_id])
      purchase.merge!(name: listing.original_name, pack: listing.package_attributes, eur_per: Pricing::UnitPrice.for(listing, purchase))
    end
    plan
  end

  def split_plan(single)
    plan = solve(@packs)
    result = plan.except(:purchases)
    return result if plan[:missing_ids].any?

    result.merge(
      stores: plan[:purchases].group_by { |quote| quote[:store_id] },
      savings_cents: (single[:total_cents] - plan[:total_cents] if single)
    )
  end
end
