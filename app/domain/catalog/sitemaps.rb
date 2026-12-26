# frozen_string_literal: true

class Catalog::Sitemaps
  ROOTS = {
    "rimi" => "https://www.rimi.lt/e-parduotuve/sitemap.xml",
    "lastmile" => "https://www.lastmile.lt/sitemap.xml"
  }.freeze
  PARTS = {
    "rimi" => %r{\Ahttps://www\.rimi\.lt/e-parduotuve/sitemaps/products/siteMap_rimiLtSite_Product_lt_\d{1,3}\.xml\z},
    "lastmile" => %r{\Ahttps://www\.lastmile\.lt/sitemap-\d{1,3}\.xml\z}
  }.freeze
  FOOD = %w[duonos-gaminiai- pieno-produktai-ir-kiausiniai bakaleja saldumynai-ir-uzkandziai mesa-ir-zuvis-
    saldytas-maistas gerimai rimi-konditerija-ir-kulinarija -vikis-prekiu-krautuvele -honest-bite-prekiu-krautuvele augaliniai-produktai].freeze
  BABY = %w[kudikiu-tyreles kudikiu-uzkandziai kudikiu-koses kudikiu-gerimai pieno-misiniai].freeze
  NONFOOD = /(?:^|-)(?:knyga|laikrastis|zurnalas|zaislas|pasaras|katems|sunims|sampunas|kojines|skalbimo)(?:-|\z)/i

  def initialize(source)
    @source = source
    @root = ROOTS.fetch(source)
    @parts = PARTS.fetch(source)
    @client = Retail::Client.new(self)
  end

  def allowed?(url)
    url == @root || @parts.match?(url)
  end

  def each_page
    parts = links(@root).grep(@parts).uniq
    raise Retail::Client::Failure unless parts.size.between?(1, 100)

    parts.each do |part|
      yield links(part).filter_map { |url| product(url) }
    end
  end

  private

  def links(url)
    @client.get(url).css("loc").map { |node| node.text.strip }
  end

  def product(url)
    if @source == "rimi"
      return unless Retail::Rimi.allowed?(url) && Retail::Rimi.product?(url) && food?(url)

      id = url.split("/").last
    else
      return unless Retail::Lastmile.allowed?(url)

      slug = url.split("/").last
      return if NONFOOD.match?(slug)

      id = slug[/-(\d{1,20})\z/, 1]
    end
    { external_id: id, url: url } if id
  end

  def food?(url)
    category, group = url.split("/produktai/").last.split("/")
    case category
    when "vaiku-ir-kudikiu-prekes" then BABY.include?(group)
    when "vaisiai-darzoves-ir-geles" then group != "geles"
    when "alkoholiniai-ir-nealkoholiniai-gerimai" then %w[nealkoholiniai-gerimai alus brendis degtine dzinas kokteiliai konjakas romas sidras tekila trauktine-ir-likeris viskis vynas].include?(group)
    else FOOD.include?(category)
    end
  end
end
