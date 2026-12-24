# frozen_string_literal: true

class ImportRow < ApplicationRecord
  belongs_to :retail_import

  def details
    missing = Item::NUTRIENTS.map(&:to_s) - (proposal || {}).keys
    attributes.merge("missing" => missing)
  end
end
