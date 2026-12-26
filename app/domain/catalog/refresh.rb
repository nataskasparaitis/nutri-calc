# frozen_string_literal: true

class Catalog::Refresh
  def initialize(run)
    @store = run.store
    @nutrition = run.operation == "recover_nutrition"
    @prices = run.operation == "refresh_prices"
    @dry_run = run.dry_run
    @reader = Catalog::Reader.new(@store)
    @provider = Retail::Sources.for(@store)
    @flyers = {}
  end

  def discover(&block)
    scope = StoreItem.confirmed.where(store: @store)
    scope = Catalog::RecoverNutrition.scope(scope) if @nutrition
    if @prices && @store.source == "barbora"
      Catalog::PriceCards.new(scope).each_page(&block)
    end
    # The unique checkpoint key keeps any earlier verified category observations.
    scope.find_in_batches(batch_size: 250) do |listings|
      block.call(listings.map do |listing|
        { external_id: listing.external_id, url: listing.source_url, item_id: listing.item_id, listing_id: listing.id }
      end)
    end
  end

  def prepare(input)
    listing = StoreItem.find_by(id: input[:listing_id], store: @store, item_id: input[:item_id])
    return -> { "review" } unless listing && listing.source_url == input[:url] && @provider.allowed?(input[:url])

    verifier = Retail::Refresh.new(listing, flyers: @flyers)
    data, time = download(input, verifier)
    lambda do
      listing.lock!
      if listing.item_id != input[:item_id] || listing.source_url != input[:url] || !data || !compatible?(verifier, listing, data)
        "review"
      elsif @nutrition
        Catalog::RecoverNutrition.call(listing, data, dry_run: @dry_run)
      elsif @prices
        observe(verifier, data, time)
      else
        Catalog::ProductUpdate.new(listing, data).call(dry_run: @dry_run)
      end
    end
  end

  private

  def compatible?(verifier, listing, data)
    if !@prices && !@nutrition && data[:barcode] && listing.item.barcode.nil?
      # ProductUpdate checks the new GTIN while holding the item's lock.
      verifier.compatible?(data.except(:barcode))
    else
      verifier.compatible?(data)
    end
  end

  def download(input, verifier)
    if input[:price_cents] && Time.iso8601(input[:checked_at]) > 15.minutes.ago
      data = input.slice(:external_id, :name).merge(price: { price_cents: input[:price_cents] })
      return [ data, Time.iso8601(input[:checked_at]) ]
    end

    time = Time.current
    data = if @provider.respond_to?(:entries)
      verifier.read(@provider)
    else
      @reader.read(input)
    end
    [ data, time ]
  end

  def observe(verifier, data, time)
    return "review" unless data[:price]
    return "verified" if @dry_run

    verifier.record(data, time).to_s
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    "review"
  end
end
