# frozen_string_literal: true

# Audit complete panels too. A missing conversion is not evidence that the unit is wrong.
class Catalog::LabelAudit
  def initialize(sources: Catalog::LabelSources.new)
    @sources = sources
  end

  def each(scope = Item.active)
    @pending = NutritionMatch.pending.where(reason: Catalog::UnitReview::REASON).pluck(:item_id).to_set
    scope.preload(store_items: :store).find_each do |item|
      evidence = @sources.for(item)
      panel = item.slice(*Item::LABEL_FIELDS).compact.symbolize_keys
      issues = checks(item, panel, evidence)
      next if issues.empty? && evidence.empty?

      yield item, { id: item.id, name: item.name, barcode: item.barcode, pack: item.package_attributes,
        nutrition_source: item.nutrition_source, unit: unit(panel), nutrients: panel.transform_values(&:to_f), issues: issues, evidence: evidence }
    end
  end

  private

  def unit(panel)
    return if panel.empty?

    panel.keys.intersect?(Item::VOLUME_NUTRIENTS) ? "ml" : "g"
  end

  def checks(item, panel, evidence)
    issues = []
    issues << "unknown_unit" if @pending.include?(item.id)
    if unit(panel) == "ml" && !(item.package_weight_grams && item.package_volume_ml)
      issues << "missing_conversion"
    end
    issues << "incomplete" if panel.size < Item::NUTRIENTS.size
    issues << "check_pack" if pack_conflict?(item)
    evidence.each do |source|
      if source[:unverified_label]
        issues << "unknown_unit"
        next
      end

      proposed = source.fetch(:nutrients)
      issues << "different_units" if panel.any? && unit(proposed) != unit(panel)
      issues << "different_values" if proposed.any? { |key, value| panel[key] && panel[key] != value.to_d }
    end
    issues.uniq
  end

  def pack_conflict?(item)
    names = [ item.name, *item.store_items.map(&:original_name) ]
    names.any? { |name| self.class.pack_conflict?(name, item) }
  end

  def self.pack_conflict?(name, item)
    sizes = name.scan(/(?<![\p{L}\d.,])(?:\d+\s*[x×]\s*)?\d+(?:[.,]\d+)?\s*(?:kg|g|ml|l)\b(?!\.?\s*proteino)/i)
    sizes.any? do |size|
      Retail::Quantity.parse(size).any? { |field, n| item[field] != n.to_d }
    end
  end
end
