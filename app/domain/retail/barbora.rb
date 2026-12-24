# frozen_string_literal: true

class Retail::Barbora
  ROOT = "https://barbora.lt"
  PATH = %r{\Ahttps://barbora\.lt/(?:p|produktai|c/[\w-]+)/[\w-]+(?:\?page=\d{1,3})?\z}

  def self.allowed?(url)
    url.to_s.bytesize <= 2048 && PATH.match?(url.to_s)
  end

  def self.product?(url)
    !url.include?("/c/")
  end

  def self.links(document)
    document.css('a[href^="/p/"]').map { |link| ROOT + link["href"] }.select { |url| allowed?(url) }
  end

  def self.next_page(document)
    link = document.at_css('a[rel="next"][href]')
    ROOT + link["href"] if link
  end

  def self.read(url)
    page = Retail::Client.new(self).get(url)
    name = page.css("h1").first.try(:text).to_s.squish
    node = page.at_css("[data-cnstrc-item-id]")
    raise Retail::Client::Failure unless name.present? && node

    net = name.split(", ").last
    quantity = Retail::Quantity.parse(net)
    {
      name: name, variant: name, source_url: url, external_id: node["data-cnstrc-item-id"],
      original_quantity: net, review_quantity: quantity.empty?, price: Retail::BarboraOffer.new(node).read
    }.compact.merge(quantity)
  end
end
