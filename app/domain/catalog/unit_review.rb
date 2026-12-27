# frozen_string_literal: true

# A comparison-price unit is not evidence of the nutrition reference. Keep
# unknown values out of the food and ask for an explicit unit under review.
class Catalog::UnitReview
  REASON = "unknown_unit"
  DECISIONS = { "accept_g" => "g", "accept_ml" => "ml" }.freeze

  def self.queue(listing, data, dry_run: false)
    values = data[:unverified_label]
    return unless values

    item = listing.item
    return if item.protected_label? || item.slice(*Item::LABEL_FIELDS).compact.any?

    match = NutritionMatch.new(item: item, source: listing.store.source, source_name: listing.original_name,
      source_url: listing.source_url, state: "pending", reason: REASON,
      proposed: values.stringify_keys, baseline: NutritionMatch.baseline_for(item))
    match.record! unless dry_run
    "review"
  end

  def initialize(match)
    @match = match
  end

  def compatible?(item)
    return false if item.protected_label? || item.slice(*Item::LABEL_FIELDS).compact.any?
    return false unless item.store_items.exists?(source_url: @match.source_url, original_name: @match.source_name)

    values = @match.proposed
    values.any? && values.all? do |name, n|
      Nutrition::Calculate::NUTRIENTS.include?(name) && n.is_a?(Numeric) && n.finite? && n == n.round(2) &&
        n.between?(0, name == "calories" ? Item::MAX_CALORIES_PER_100G : 100)
    end && values.values_at("fat", "protein", "carbohydrate").compact.sum <= 102
  end

  def apply!(item, decision)
    unit = DECISIONS.fetch(decision)
    fields = @match.proposed.transform_keys { |name| "#{name}_per_100#{unit}" }
    item.update!(fields.merge(nutrition_source: { status: "verified", source: @match.source,
      url: @match.source_url, unit: unit }))
  end
end
