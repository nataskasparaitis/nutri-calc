# frozen_string_literal: true

module HasPackage
  extend ActiveSupport::Concern

  FIELDS = %i[package_weight_grams package_volume_ml package_count].freeze

  included do
    validates(*FIELDS, numericality: { greater_than: 0, less_than: 10_000_000 }, allow_nil: true)
    validates :package_count, numericality: { only_integer: true }, allow_nil: true
    validate :package_precision
  end

  def package_attributes
    {
      package_weight_grams: package_weight_grams&.to_f,
      package_volume_ml: package_volume_ml&.to_f,
      package_count: package_count
    }.compact
  end

  private

  def package_precision
    FIELDS.each do |field|
      raw = read_attribute_before_type_cast(field)
      next if raw.nil?

      errors.add(field, :invalid) unless raw.to_s.match?(/\A\d{1,7}(?:\.\d{1,2})?\z/)
    end
  end
end
