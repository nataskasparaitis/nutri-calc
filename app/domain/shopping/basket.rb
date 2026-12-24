# frozen_string_literal: true

class Shopping::Basket
  def initialize(lines, stores, options)
    @stores = stores
    @groups = lines.includes(:item, :alternative_group).group_by { |line| [ line.item_id, line.alternative_group_id ] }
    group_ids = @groups.keys.map(&:last).compact
    @alternatives = Alternative.where(alternative_group_id: group_ids).group_by(&:alternative_group_id)
    ids = @groups.keys.map(&:first).compact + @alternatives.values.flatten.map(&:item_id)
    listings = StoreItem.confirmed.where(store: stores, item_id: ids)
    prices = ItemPrice.latest.where(store_item: listings).includes(:store_item).order(:store_item_id)
    @packs = prices.map { |price| Shopping::Pack.new(price, options) }
  end

  def call(split: false)
    quotes = @stores.map { |store| single(store) }
    complete, incomplete = quotes.partition { |quote| quote[:total_cents] }
    result = {
      ranked: complete.sort_by { |quote| quote[:total_cents] }, incomplete: incomplete,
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

  def split_plan(single)
    solver = Shopping::Allocation.new
    missing = []
    groups = @groups.values.map do |lines|
      choices = solver.choices(lines, eligible(lines, @packs))
      missing.concat(lines.map(&:id)) if choices.empty?
      choices
    end
    return { missing_ids: missing, total_cents: nil } if missing.any?

    plan = solver.combine(groups)
    total = solver.total(plan)
    {
      total_cents: total, missing_ids: [], stores: plan.group_by { |quote| quote[:store_id] },
      savings_cents: (single[:total_cents] - total if single)
    }
  end

  def single(store)
    missing = []
    packs = @packs.select { |pack| pack.listing.store_id == store.id }
    purchases = @groups.values.filter_map do |lines|
      choices = eligible(lines, packs).filter_map do |pack|
        count = pack.required(lines)
        pack.quote(count.ceil) if count
      end
      best = choices.min_by { |choice| choice[:total_cents] }
      missing.concat(lines.map(&:id)) unless best
      best
    end
    {
      store: store.details, purchases: purchases, missing_ids: missing,
      total_cents: (purchases.sum { |purchase| purchase[:total_cents] } if missing.empty?)
    }
  end
end
