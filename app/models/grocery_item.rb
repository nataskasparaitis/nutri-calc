# frozen_string_literal: true

class GroceryItem < ApplicationRecord
  belongs_to :grocery_list, touch: true
  belongs_to :grocery_trip, optional: true
  belongs_to :checked_by, class_name: "User", optional: true
  belongs_to :item, optional: true
  belongs_to :alternative_group, optional: true
  has_many :grocery_comments

  UNITS = { "grams" => "kg", "ml" => "litre", "pieces" => "piece", "packs" => "pack" }.freeze

  normalizes :name, with: ->(name) { Sanitize::Text.for(name) }
  validates :name, presence: true, length: { maximum: 191 }

  def needs_review?
    return true unless quantity && (item || alternative_group)
    return true if item && item.deleted_at?
    return false if unit == "packs"

    expected = UNITS.fetch(unit)
    return alternative_group.unit != expected if alternative_group

    item.public_send(AlternativeGroup::UNITS.fetch(expected)).nil?
  end

  def revision
    updated_at.utc.iso8601(6)
  end

  def details
    attributes.except("checked_by_id", "grocery_trip_id").merge(
      "checked_by" => checked_by&.nickname,
      "needs_review" => needs_review?, "revision" => revision, "linked_name" => (item || alternative_group)&.name,
      "image_url" => item&.image_url, "package" => item&.package_attributes, "group_unit" => alternative_group&.unit
    )
  end
end
