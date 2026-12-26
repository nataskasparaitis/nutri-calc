# frozen_string_literal: true

class Retail::RimiProduct
  def initialize(page, url)
    @page = page
    @url = url
    @id = url.split("/").last
  end

  def read
    product = metadata
    raise Retail::Client::Failure unless product && product["name"].present?

    offers = product["offers"] || {}
    raise Retail::Client::Failure unless offers.is_a?(Hash)

    info = details
    net = attribute(info, "Grynasis kiekis")
    size = Retail::Quantity.parse(net)
    size.merge!(Retail::PackWeight.read(product["name"], size[:package_volume_ml]))
    barcode = product["gtin13"]
    {
      external_id: @id, source_url: @url, name: product["name"], variant: product["name"],
      brand: attribute(info, "Prekės ženklas"), image_url: Array(product["image"]).first,
      barcode: Items::Barcode.valid?(barcode) ? barcode : nil,
      price: Retail::RimiOffer.new(@page.at_css(".product__main-info"), offers).read,
      original_quantity: net, review_quantity: size.empty?
    }.compact.merge(size).merge(nutrients(info, size))
  end

  private

  def metadata
    @page.css('script[type="application/ld+json"]').filter_map do |script|
      JSON.parse(script.text.tr("\r\n\t", "   "))
    rescue JSON::ParserError
      nil
    end.find { |row| row.is_a?(Hash) && row["sku"].to_s == @id }
  end

  def details
    fragment = @page.css("script").text[/^\s*html:\s*("<div class=\\u0022product__details[^\r\n]*")/, 1]
    fragment ? Nokogiri::HTML.fragment(JSON.parse(fragment)) : @page
  rescue JSON::ParserError
    raise Retail::Client::Failure
  end

  def attribute(info, label)
    field = info.css("dt").find { |node| node.text.squish == label }
    field.parent.css("dd").text.squish if field
  end

  def nutrients(info, size)
    table = info.css("table").find { |node| node.css("th, td").map(&:text).join(" ").match?(/\b100\s*(?:g|ml)\b/i) }
    return {} unless table

    basis = table.text.downcase.gsub(/\s+/, "")[/100(g\/ml|ml|g)/, 1]
    return Retail::Label.read(table) if basis == "g" || (basis == "g/ml" && size[:package_weight_grams] && !size[:package_volume_ml])
    return Retail::Label.by_volume(Retail::Label.read(table)) if basis == "ml" || (size[:package_volume_ml] && !size[:package_weight_grams])

    {}
  end
end
