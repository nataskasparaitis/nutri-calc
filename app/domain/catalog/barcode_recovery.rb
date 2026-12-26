# frozen_string_literal: true

# Called under the catalog checkpoint's listing lock. Acquire the food lock
# before checking all previously attached barcodes and the active GTIN index.
class Catalog::BarcodeRecovery
  def self.compatible?(listing, data)
    item = listing.item
    code = data.fetch(:barcode)
    pack = data.slice(*HasPackage::FIELDS).compact
    return false unless Items::Barcode.valid?(code) && !item.deleted_at && item.barcode.nil?
    return false unless item.name == data[:name] && (pack[:package_weight_grams] || pack[:package_volume_ml])
    return false unless item.package_attributes == pack && listing.package_attributes == pack

    gtin = code.rjust(14, "0")
    return false if Item.active.exists?(gtin: gtin)
    return false if item.store_items.where.not(barcode: nil).pluck(:barcode).any? { |s| s.rjust(14, "0") != gtin }
    return false if Item::LABEL_FIELDS.any? { |key| data[key] && item[key] && data[key].to_d != item[key] }

    true
  end
end
