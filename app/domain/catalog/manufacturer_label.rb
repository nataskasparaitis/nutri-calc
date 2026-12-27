# frozen_string_literal: true

class Catalog::ManufacturerLabel
  REASON = "manufacturer_label"
  FIELDS = %w[calories fatContent carbohydrateContent proteinContent saltContent].zip(Item::NUTRIENTS).to_h.freeze

  def self.read(item, product)
    return unless product["name"].is_a?(String) && product["nutrition"].is_a?(Hash)
    return unless product["quantity"].is_a?(String)

    pack = Retail::Quantity.parse(product["quantity"])
    return unless pack == item.package_attributes && pack.keys.intersect?(%i[package_weight_grams package_volume_ml])
    return unless Retail::ProductKey.for(item.name, pack) == Retail::ProductKey.for(product["name"], pack)

    code = Retail::ProductBarcode.read(product)
    if product.keys.intersect?(Retail::ProductBarcode::KEYS)
      return unless code && (!item.gtin || item.gtin == code.rjust(14, "0"))
      return if Item.active.where.not(id: item.id).exists?(gtin: code.rjust(14, "0"))
    end

    label = product["nutrition"]
    panel = {}
    FIELDS.each do |name, key|
      unit = key == :calories_per_100g ? "kcal" : "g"
      amount = label[name].to_s[/\A(\d+(?:[.,]\d{1,2})?)\s*#{unit}\z/i, 1]
      panel[key] = amount.tr(",", ".").to_f if amount
    end
    return if panel.empty?

    basis = label["servingSize"].to_s.downcase.delete(" ")
    if basis == "100ml"
      panel = Retail::Label.by_volume(panel)
    elsif basis != "100g"
      return
    end
    { source: "manufacturer", name: product["name"], url: product["url"], nutrients: panel }
  end
end
