# frozen_string_literal: true

# Call inside a catalog checkpoint, after fetching and verifying the source.
class Catalog::NutritionFill
  def initialize(item, source:, name:, url:, nutrients:)
    @item = item
    @source = { source: source, source_name: name, source_url: url }
    @panel = nutrients.slice(*Item::LABEL_FIELDS).compact
  end

  def call(dry_run:, reason: nil, origin: "linked_listing")
    @item.lock! unless dry_run
    return "review" if @item.deleted_at
    return "unchanged" if @panel.empty?
    return "review" unless valid_panel?

    match = NutritionMatch.new(**@source, item: @item, proposed: @panel.stringify_keys,
      baseline: NutritionMatch.baseline_for(@item))
    return "unchanged" if match.additions.empty?

    problem = reason || conflict(match.additions.keys)
    match.assign_attributes(state: problem ? "pending" : "filled", reason: problem || origin)
    return "unchanged" unless dry_run || match.record!

    return "review" if problem

    @item.update!(match.additions) unless dry_run
    "filled"
  end

  private

  def valid_panel?
    return false unless @panel.values.all? { |n| n.is_a?(Numeric) && n.finite? && n == n.round(2) }

    return false if @panel.values_at(:fat_per_100g, :protein_per_100g, :carbohydrate_per_100g).compact.sum > 102

    candidate = Item.new(@panel)
    return false if candidate.volume_label? && @panel.keys.intersect?(Item::NUTRIENTS)

    @panel.all? do |key, value|
      value.between?(0, key.to_s.start_with?("calories") ? 999.99 : 100)
    end
  end

  def conflict(missing)
    return "previously_cleared" if @item.protected_label?

    return "different_units" if @item.volume_label? && @panel.keys.intersect?(Item::NUTRIENTS)
    return "different_units" if @item.slice(*Item::NUTRIENTS).compact.any? && @panel.keys.intersect?(Item::VOLUME_NUTRIENTS)
    return "different_values" if @panel.any? { |key, value| @item[key] && @item[key] != value.to_d }

    snapshot = CatalogSnapshot.find_by(item: @item)
    return "previously_cleared" if snapshot && missing.intersect?(snapshot.recorded.compact.keys)

    prior = NutritionMatch.where(item: @item, state: %w[filled accepted])
    "previously_cleared" if prior.any? { |entry| entry.additions.keys.intersect?(missing) }
  end
end
