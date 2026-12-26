# frozen_string_literal: true

# Read a local JSON Lines export. URLs are only provenance for a human reviewer.
# Never fetch an operator-supplied URL from a worker.
class Catalog::EvidenceFile
  def self.read(path, provider:, apply:)
    counts = Hash.new(0)
    File.foreach(path) do |line|
      row = JSON.parse(line)
      outcome = Item.transaction do
        next unless row.is_a?(Hash) && row["item_id"].is_a?(Integer) && Recipes::Photos.valid_url?(row["url"])

        item = Item.active.lock(apply).find_by(id: row["item_id"])
        next unless item

        evidence = provider.read(item, row)
        next unless evidence

        Catalog::NutritionFill.new(item, **evidence).call(dry_run: !apply, reason: provider::REASON)
      end
      counts[outcome || "skipped"] += 1
    rescue JSON::ParserError
      counts["invalid_json"] += 1
    end
    counts
  end
end
