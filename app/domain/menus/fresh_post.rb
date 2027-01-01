# frozen_string_literal: true

require "open3"

class Menus::FreshPost < Menus::Source
  include Menus::Reference
  include Menus::LithuanianPanel

  NAME = "Fresh Post"
  INDEX = "https://freshpost.lt/"
  SCRIPT = Rails.root.join("frontend/scripts/fresh-post.mjs").to_s
  URL = /\A#{Regexp.escape(INDEX)}\z/

  def read
    output, _, status = Open3.capture3("node", SCRIPT)
    raise "Fresh Post menu unavailable. Check Playwright and Chromium." unless status.success?

    parse(JSON.parse(output))
  end

  def parse(products)
    products.uniq { |dish| dish.fetch("id") }.filter_map do |dish|
      name = dish.fetch("title").squish
      next if name.match?(/maišel|šakutė|šaukštai|\Adienos sriuba\z/i)

      # Guests choose their own shop. Stock and the order of shops can change on each visit.
      url = "#{INDEX}#product-#{dish.fetch('id')}"
      photo = dish["photo"].to_s
      image = "https://images.dserve.app/#{photo}" if photo.match?(/\A[\w-]+\.(?:png|jpe?g|webp)\z/i)
      product(name, url, image, dish["description"].to_s.squish)
    end
  end

  private

  def product(name, url, image, text)
    panel = text.split(/Maistinė vertė/i).last.to_s
    if !panel.match?(/kcal/i) || panel.scan(/kcal/i).many?
      return portion(name, url, {}, image: image, note: "No single confirmed label for this dish.")
    end

    data = parse_panel(panel.delete("~"))
    if panel.match?(/100\s*ml\b/i)
      return drink(name, url, image, data, panel)
    end

    if panel.match?(/100\s*g\b/i)
      exclusions = panel[/\(([^)]*\bbe\s+[^)]*)\)/i, 1]
      note = "Per 100 g (#{exclusions.truncate(180)})." if exclusions
      row = from_reference(name, url, data, image: image, grams: nil, weighed_note: note)
    else
      row = portion(name, url, data, image: image, note: panel[/\bkcal (be [^)]+)/i, 1] || "Values refer to one serving.")
    end
    row[:nutrition_source]["estimated"] = true
    row
  end

  def drink(name, url, image, data, panel)
    quantity = name[/\d+(?:[.,]\d+)?\s*(?:ml|l)\.?\z/i]
    ml = Retail::Quantity.parse(quantity)[:package_volume_ml]
    unless ml
      return portion(name, url, {}, image: image, note: "No confirmed volume for the 100 ml label.")
    end

    note = energy_warning(panel, data) if data.values.none?(&:nil?)
    data[:calories_per_portion] = nil if note
    totals = data.transform_values { |value| (value * ml.to_d / 100).round(2) if value }
    portion(name, url, totals, image: image, ml: ml, note: note || "Scaled from the published 100 ml label.")
  end
end
