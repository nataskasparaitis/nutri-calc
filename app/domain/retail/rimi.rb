# frozen_string_literal: true

class Retail::Rimi
  ROOT = "https://www.rimi.lt"
  PATH = %r{\Ahttps://www\.rimi\.lt/e-parduotuve/(?:lt/)?produktai/(?:[a-zA-Z0-9_-]+/)+(?:p/\d+|c/[\w-]+(?:\?currentPage=\d{1,3})?)\z}

  def self.allowed?(url)
    url.to_s.bytesize <= 2048 && PATH.match?(url.to_s)
  end

  def self.product?(url)
    url.include?("/p/")
  end

  def self.read(url)
    Retail::RimiProduct.new(Retail::Client.new(self).get(url), url).read
  end

  def self.links(document)
    document.css("a.card__url[href]").filter_map do |link|
      url = ROOT + link["href"]
      url if allowed?(url) && url.include?("/p/")
    end
  end

  def self.next_page(document)
    link = document.at_css('a[rel="next"][href]')
    ROOT + link["href"] if link
  end
end
