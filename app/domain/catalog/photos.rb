# frozen_string_literal: true

# Only public raster assets on the retailers' product paths can be fetched.
# Retail::Client bounds response size, time and host rate. No redirects.
class Catalog::Photos
  PATHS = {
    "rimibaltic-res.cloudinary.com" => "/image/upload/",
    "cdn.barbora.lt" => "/products/",
    "client.lastmile-delivery.pickitoo.app" => "/media/import/photos/",
    "offers.maxima.lt" => "/media/MarketingOffer/",
    "iki.lt" => "/wp-content/uploads/",
    "www.lidl.lt" => "/assets/"
  }.freeze

  def self.allowed?(url)
    return false unless Recipes::Photos.valid_url?(url)

    uri = URI(url)
    prefix = PATHS[uri.host]
    prefix.present? && uri.port == 443 && !uri.query && !uri.fragment && uri.path.start_with?(prefix) &&
      !uri.path.match?(/%|\.\./)
  end

  def initialize(write:)
    @write = write
    @client = Retail::Client.new(self.class)
    @blocked = Set.new
  end

  def fetch(url)
    return unless self.class.allowed?(url)

    key = CatalogPhoto.key(url)
    cached = CatalogPhoto.where(url_key: key).pick(:fingerprint)
    return cached if cached

    host = URI(url).host
    return if @blocked.include?(host)

    bytes = Catalog::PhotoDecoder.call(@client.download(url))
    CatalogPhoto.insert_all([ { url_key: key, fingerprint: bytes } ]) if bytes && @write
    bytes
  rescue Retail::Client::Blocked
    @blocked.add(host)
    nil
  rescue Retail::Client::Failure, SystemCallError
    nil
  end

  def blocked?
    @blocked.any?
  end
end
