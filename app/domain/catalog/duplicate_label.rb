# frozen_string_literal: true

# Compare the same nutrition basis only. Small differences across shops can
# nominate a product for review, but cannot authorize a link.
class Catalog::DuplicateLabel
  REVIEW_GAPS = [ 3, 0.5, 0.5, 0.5, 0.1 ].freeze

  def initialize(item, data)
    fields = item.volume_label? ? Item::VOLUME_NUTRIENTS : Item::NUTRIENTS
    @gaps = fields.map { |field| (data[field].to_d - item[field]).abs if data[field] && item[field] }
    @usable = !item.nutrition_estimate && !@gaps.first.nil? && @gaps.first(4).compact.size >= 3 &&
      (Item::LABEL_FIELDS - fields).none? { |field| data[field] }
  end

  def agree?
    @usable && @gaps.compact.all?(&:zero?)
  end

  def close?
    @usable && @gaps.zip(REVIEW_GAPS).all? { |gap, tolerance| gap.nil? || gap <= tolerance }
  end
end
