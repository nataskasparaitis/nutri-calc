# frozen_string_literal: true

# Read only product-level identifiers. A retailer SKU is not a trade barcode.
class Retail::ProductBarcode
  KEYS = %w[gtin gtin8 gtin12 gtin13 gtin14 ean ean13 barcode].freeze

  def self.read(product)
    values = product.values_at(*KEYS).compact.uniq
    values.first if values.one? && Items::Barcode.valid?(values.first)
  end
end
