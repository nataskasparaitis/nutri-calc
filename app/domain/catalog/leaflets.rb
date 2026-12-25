# frozen_string_literal: true

class Catalog::Leaflets
  PAGES = {
    "maxima" => [ "https://www.maxima.lt/pasiulymai" ],
    "lidl" => [ "https://www.lidl.lt/c/store/svarbiausios-sios-savaites-akcijos/a10023711" ],
    "iki" => %w[bakaleja duona-ir-jos-gaminiai gerimai-kava-arbata pieno-gaminiai-ir-kiausiniai saldumynai-ir-konditerija
      sviezia-mesa-ir-jos-gaminiai vaisiai-ir-darzoves zuvis-ir-kulinarija].map { |slug| "https://iki.lt/akcijos/#{slug}/" }
  }.freeze

  def initialize(source)
    @source = source
    @provider = Retail::Sources::PROVIDERS.fetch(source)
  end

  def each_page
    PAGES.fetch(@source).each do |url|
      page = Retail::Client.new(@provider).get(url)
      if @source == "maxima"
        page.css("[data-offercard-offer-id]").each do |card|
          card.remove unless card["data-categories-multiple"].to_s.match?(/\bSG_CATEGORY_(?:[1-9]|1[0129])\b/)
        end
      end
      batch = @provider.new.parse(page, url).filter_map do |offer|
        next if offer[:excluded]

        { external_id: offer.fetch(:external_id), url: offer.fetch(:source_url), offer: offer, checked_at: Time.current.iso8601 }
      end
      yield batch
    end
  end
end
