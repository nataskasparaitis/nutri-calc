# frozen_string_literal: true

# Retain the exact source panel and the food it was compared with, including
# successful automatic fills. Reruns must respect earlier review decisions.
class NutritionMatch < ApplicationRecord
  belongs_to :item
  belongs_to :reviewer, class_name: "User", optional: true

  scope :pending, -> { where(state: "pending").joins(:item).merge(Item.active) }

  def self.baseline_for(item)
    item.attributes.slice("name", "barcode", *HasPackage::FIELDS.map(&:to_s), *Item::LABEL_FIELDS.map(&:to_s)).as_json
      .merge(item.nutrition_source ? { "nutrition_source" => item.nutrition_source } : {})
  end

  def additions
    proposed.select { |key, _| baseline.fetch(key).nil? }
  end

  def record!
    evidence = [ item_id, source, source_url, source_name, baseline.sort, proposed.sort ]
    self.fingerprint = Digest::SHA256.hexdigest(evidence.to_json)
    return false if self.class.exists?(fingerprint: fingerprint)

    save!
  end
end
