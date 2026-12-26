# frozen_string_literal: true

class ImportRow < ApplicationRecord
  belongs_to :retail_import

  def details
    keys = (proposal || {}).keys
    fields = keys.intersect?(Item::VOLUME_NUTRIENTS.map(&:to_s)) ? Item::VOLUME_NUTRIENTS : Item::NUTRIENTS
    missing = fields.map(&:to_s) - keys
    attributes.merge("missing" => missing)
  end
end
