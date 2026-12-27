# frozen_string_literal: true

# Only values last written by this listing are eligible for replacement.
# Untracked fields on existing foods are treated as manually maintained.
class CatalogSnapshot < ApplicationRecord
  FIELDS = [ :image_url, *Item::LABEL_FIELDS ].freeze

  belongs_to :item
  belongs_to :store_item

  def self.capture!(listing)
    create!(item: listing.item, store_item: listing, recorded: listing.item.attributes.slice(*FIELDS.map(&:to_s)))
  end

  def changes_for(data)
    data.slice(*FIELDS).compact.select do |field, value|
      next false if item.protected_label? && Item::LABEL_FIELDS.include?(field)

      previous = recorded[field.to_s]
      current = item[field]
      current.as_json == previous && current != value && item.class.type_for_attribute(field.to_s).cast(value) != current
    end
  end
end
