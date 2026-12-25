# frozen_string_literal: true

class Retail::Lastmile
  class Unsupported < Retail::Client::Failure; end

  PRODUCT = %r{\Ahttps://www\.lastmile\.lt/chain/IKI/product/[\w-]{1,255}\z}

  def self.allowed?(url)
    PRODUCT.match?(url.to_s)
  end

  def self.product?(url)
    allowed?(url)
  end

  def self.read(url)
    Retail::LastmileProduct.new(Retail::Client.new(self).get(url), url).read
  end
end
