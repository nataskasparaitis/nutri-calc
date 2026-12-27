# frozen_string_literal: true

class Catalog::Importer < Catalog::Discovery
  def initialize(run)
    super(run.store)
    @photos = Catalog::Photos.new(write: !run.dry_run)
    @reader = Catalog::Reader.new(@store)
    @publisher = Catalog::Publisher.new(run)
  end

  def prepare(input)
    data = @reader.read(input)
    checked_at = input[:checked_at] || Time.current
    if data && data.dig(:price, :available) != false
      data = data.merge(fingerprint: @photos.fetch(data[:image_url]))
    end
    lambda do
      outcome = @publisher.call(data, checked_at)
      # Sitemap entries start with just a store code and URL. Keep the name
      # alongside the review outcome so the dashboard can identify the food.
      yield data.fetch(:name) if outcome == "review" && block_given?
      outcome
    end
  end
end
