# frozen_string_literal: true

class Catalog::Reader
  IMAGE_HOSTS = %w[rimibaltic-res.cloudinary.com cdn.barbora.lt offers.maxima.lt iki.lt www.lidl.lt client.lastmile-delivery.pickitoo.app].freeze
  EXCLUDED = /maisto papild|kačių kraikas|valiklis|pašaras|katėms|šunims|įvairių rūšių|asortimentui/i

  def initialize(store)
    @store = store
    @provider = Retail::Sources.for(store)
  end

  def read(input)
    url = input.fetch(:url)
    return unless @provider.allowed?(url)

    data = input[:offer] || download(url)
    return unless data && data[:external_id] == input[:external_id] && data[:source_url] == url
    return if input[:category] && input[:category] != data[:category]
    return if input[:name] && input[:name].squish != data[:name]
    return if EXCLUDED.match?(data.fetch(:name)) || Items::CategoryName::PET_FOOD.match?(data[:name])

    image = data[:image_url]
    data.delete(:image_url) unless Recipes::Photos.valid_url?(image) && IMAGE_HOSTS.include?(URI(image).host)
    data[:package_count] = data[:package_count].to_i if data[:package_count] && data[:package_count].to_i == data[:package_count]
    data
  rescue Retail::Lastmile::Unsupported
    nil
  end

  private

  def download(url)
    if @store.source == "barbora"
      return Catalog::BarboraProduct.new(Retail::Client.new(@provider).get(url), url).read
    end

    @provider.read(url)
  end
end
