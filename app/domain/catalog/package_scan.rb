# frozen_string_literal: true

require "open3"

class Catalog::PackageScan
  NORMALIZE = %w[-auto-orient -background white -alpha remove -alpha off -resize 1800x1800> -strip png24:-].freeze

  def self.call(item, path: nil)
    bytes = if path
      File.binread(path, Retail::Client::MAX_BYTES + 1)
    elsif Catalog::Photos.allowed?(item.image_url)
      Retail::Client.new(Catalog::Photos).download(item.image_url)
    end
    return unless bytes && bytes.bytesize <= Retail::Client::MAX_BYTES

    image = Catalog::PhotoDecoder.raster(bytes, NORMALIZE)
    return unless image

    output, _, status = Open3.capture3("node", Rails.root.join("tools/label-scanner/scanner.cjs").to_s,
      stdin_data: image, binmode: true)
    raise "Package scanner failed. Check the Node dependencies and image." unless status.success?

    result = JSON.parse(output)
    code = result["barcode"]
    { item_id: item.id, name: item.name, pack: item.package_attributes, image_url: (item.image_url unless path),
      barcode: (code if Items::Barcode.valid?(code)), nutrients: Catalog::PhotoLabel.read(result.fetch("text")),
      status: "unverified" }.compact
  rescue Retail::Client::Missing
    nil
  end
end
