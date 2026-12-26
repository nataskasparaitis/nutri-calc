# frozen_string_literal: true

class Catalog::BarboraPages
  ROOT = "https://barbora.lt/sitemap-categories.xml"
  CATEGORY = %r{\Ahttps://barbora\.lt/c/(?:4X7M|8ES4|JZV8|KP8A|KVGA|Z1ZC|2CAG|3MVR|ASL0|KS2A|BXX1|G4H5|J0X8|MBOZ|RJP2|0NJH|9HTJ|PKOV|WGUQ)/[\w-]+(?:/[\w-]+)?(?:\?page=\d{1,3})?\z}

  def self.grocery?(row)
    return true if row["isAlcohol"] == false

    row["isAlcohol"] == true && %r{\Ac/[\w-]+/gerimai/(?:alus|vynas|sidras-ir-kokteiliai|stiprieji-alkoholiniai-gerimai)(?:/|\z)}.match?(row["categoryPathUrl"])
  end

  def initialize
    @client = Retail::Client.new(self)
  end

  def allowed?(url)
    url == ROOT || CATEGORY.match?(url)
  end

  def each_page
    roots = @client.get(ROOT).css("loc").map { |loc| loc.text.strip }.grep(CATEGORY).uniq
    raise Retail::Client::Failure if roots.empty?

    roots.each do |root|
      page = 1
      loop do
        url = page == 1 ? root : "#{root}?page=#{page}"
        rows = Retail::BarboraData.new(@client.get(url)).objects
        pages = page_count(rows, page)
        yield rows.filter_map { |row| product(row, root) }
        break if page >= pages

        page += 1
      end
    end
  end

  private

  def page_count(rows, page)
    info = rows.find { |row| row["limit"] == 60 && row["offset"] == (page - 1) * 60 }
    raise Retail::Client::Failure unless info && info["count"].is_a?(Integer) && info["count"].between?(0, 6000)

    info["count"].ceildiv(60)
  end

  def product(row, root)
    return unless row["status"] == "active" && self.class.grocery?(row) && row["id"].to_s.match?(/\A\d{1,40}\z/)
    return unless row["categoryPathUrl"].to_s.split("/").drop(2).first(root.split("/").size - 5) == root.split("/").drop(5)
    return unless row["title"].present? && row["url"].to_s.match?(/\A[\w-]+\z/)

    {
      external_id: row["id"].to_s, url: "https://barbora.lt/p/#{row['url']}",
      name: row["title"], category: row["categoryPathUrl"], regular: (row["price"] if row["promotion"].nil?)
    }.compact
  end
end
