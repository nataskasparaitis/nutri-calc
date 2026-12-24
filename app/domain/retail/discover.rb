# frozen_string_literal: true

class Retail::Discover
  MAX_PAGES = 20

  def initialize(provider)
    @provider = provider
    @client = Retail::Client.new(provider)
  end

  def call(url, limit: 500)
    listings = {}
    MAX_PAGES.times do
      page = @client.get(url)
      previous_size = listings.size
      @provider.links(page).each { |link| listings[link.split("/").last] ||= link }
      break if previous_size == listings.size

      url = @provider.next_page(page)
      return { urls: listings.values, complete: true } if !url && listings.size <= limit
      break if listings.size >= limit
    end
    incomplete(listings, limit)
  rescue Retail::Client::Failure
    incomplete(listings, limit)
  end

  private

  def incomplete(listings, limit)
    { urls: listings.values.first(limit), complete: false }
  end
end
