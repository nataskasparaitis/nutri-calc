# frozen_string_literal: true

# Only an exact, plain produce name is eligible. An ordinary pack suffix is
# harmless because the source describes 100 g of the edible portion.
class Catalog::Composition
  RECORDS = YAML.safe_load_file(Rails.root.join("config/raw_produce.yml")).each_with_object({}) do |row, records|
    row.fetch("names").each { |name| records[name] = row }
  end.freeze
  PACK = /(?:,\s*|\s+)(?:kg|\d+(?:[,.]\d+)?\s*(?:kg|g|vnt\.?))\z/

  def self.suggest(apply: false)
    foods = Item.active.where(Item::LABEL_FIELDS.index_with(nil)).preload(:store_items)
    foods.find_each.filter_map do |item|
      record = lookup(item)
      next unless record

      Item.transaction do
        result = Catalog::NutritionFill.new(item, source: "composition", **record)
          .call(dry_run: !apply, reason: "generic_estimate")
        { id: item.id, name: item.name, source: record[:name], outcome: result }
      end
    end
  end

  def self.lookup(item)
    return if item.barcode || item.package_volume_ml || item.slice(*Item::LABEL_FIELDS).compact.any?

    row = record(item.name)
    return unless row && item.store_items.all? { |s| !s.barcode && !s.package_volume_ml && record(s.original_name) == row }

    { name: row.fetch("food"), url: row.fetch("url"), nutrients: Item::NUTRIENTS.zip(row.fetch("panel")).to_h }
  end

  def self.record(name)
    RECORDS[name.downcase.squish.sub(PACK, "")]
  end
end
