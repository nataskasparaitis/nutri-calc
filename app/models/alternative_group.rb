# frozen_string_literal: true

class AlternativeGroup < ApplicationRecord
  UNITS = { "kg" => :package_weight_grams, "litre" => :package_volume_ml, "piece" => :package_count }.freeze

  has_many :alternatives
  validates :name, presence: true, length: { maximum: 100 }, uniqueness: true
  validates :unit, inclusion: { in: UNITS.keys }
end
