# frozen_string_literal: true

class Retail::LastmileProduct
  IMAGE_ROOT = "https://client.lastmile-delivery.pickitoo.app/media/"

  def initialize(page, url)
    @page = page
    @url = url
  end

  def read
    @product = Retail::LastmileData.read(@page)
    name = field("productName")
    code = field("productErpCode").delete_prefix("#")
    verify!(name, code)

    label = Retail::LastmileLabel.new(@product)
    raise Retail::Lastmile::Unsupported unless label.food?(name)

    size = quantity
    size.merge!(Retail::PackWeight.read(name, size[:package_volume_ml]))
    image = @product["photoUrl"].to_s
    {
      external_id: code, source_url: @url, name: name, variant: name,
      category: ("alcohol" if @product["constraintCode"] == "alcohol"),
      barcode: Retail::ProductBarcode.read(@product),
      image_url: (image if image.start_with?(IMAGE_ROOT)),
      price: Retail::LastmileOffer.new(@page, @product).read,
      review_quantity: size.empty?
    }.compact.merge(size).merge(label.nutrients(size))
  end

  private

  def field(name)
    @page.css(%([data-testid="product-#{name}-text"])).text.squish
  end

  def verify!(name, code)
    raise Retail::Lastmile::Unsupported unless @product["isActive"] == true && @product["isApproved"] == true
    raise Retail::Lastmile::Unsupported unless code.match?(/\A\d{1,20}\z/) && code == @product["erpCode"]
    raise Retail::Lastmile::Unsupported unless @product["name"].is_a?(Hash) && name.present? && name == @product["name"]["lt"].to_s.squish
    raise Retail::Lastmile::Unsupported unless @product["slugs"].is_a?(Array) && @product["slugs"].include?(@url.split("/").last)
  end

  def quantity
    value = @product["conversionValue"].to_s
    unit = { "KG" => "kg", "L" => "l", "PCS" => "vnt" }[@product["conversionMeasure"]]
    return {} unless unit && value.match?(/\A\d{1,6}(?:\.\d{1,5})?\z/) && value.to_d.positive?
    return {} if unit == "vnt" && value.include?(".")

    result = Retail::Quantity.parse("#{value} #{unit}")
    result[:package_count] = result[:package_count].to_i if unit == "vnt"
    result
  end
end
