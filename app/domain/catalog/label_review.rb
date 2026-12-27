# frozen_string_literal: true

class Catalog::LabelReview
  def initialize(trusted_hosts: [], apply: false)
    @hosts = trusted_hosts
    @apply = apply
  end

  def call(item, report)
    baseline = NutritionMatch.baseline_for(item)
    report[:evidence].map do |row|
      next "check_manually" if row[:unverified_label]

      proposal = row[:nutrients].stringify_keys
      proposal = {} if proposal.all? { |key, n| item[key] == n }
      proposal["barcode"] = row[:barcode] if row[:barcode] && !item.barcode
      next "unchanged" if proposal.empty?

      match = NutritionMatch.new(item: item, source: row[:source], source_name: row[:name], source_url: row[:url],
        reason: Catalog::LabelCorrection::REASON, state: "pending", baseline: baseline, proposed: proposal)
      correction = Catalog::LabelCorrection.new(match)
      next "check_manually" unless correction.compatible?(item)

      auto = verified?(item, row, report)
      next auto ? "would_apply" : "would_queue" unless @apply

      persist(item, match, correction, auto)
    end
  end

  private

  def verified?(item, row, report)
    return false unless row[:source] == "manufacturer" && item.gtin && row[:barcode].to_s.rjust(14, "0") == item.gtin
    return false unless @hosts.include?(URI.parse(row[:url]).host)
    return false if report[:issues].include?("check_pack") || item.protected_label? || item.nutrition_estimate
    return false unless report[:evidence].all? { |other| other[:nutrients] == row[:nutrients] }

    snapshot = CatalogSnapshot.find_by(item: item)
    fields = Catalog::LabelCorrection::FIELDS
    snapshot && snapshot.recorded.slice(*fields) == item.attributes.slice(*fields).as_json
  end

  def persist(item, match, correction, auto)
    item.with_lock do
      next "stale" if item.deleted_at || match.baseline != NutritionMatch.baseline_for(item)

      match.state = "filled" if auto
      next "recorded" unless match.record!
      next "queued" unless auto

      correction.apply!(item)
      "applied"
    end
  end
end
