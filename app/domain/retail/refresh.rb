# frozen_string_literal: true

class Retail::Refresh
  def initialize(listing, flyers: {})
    @flyers = flyers
    @listing = listing
  end

  def call
    provider = Retail::Sources.for(@listing.store)
    return :unsupported unless provider && provider.allowed?(@listing.source_url)

    observed_at = Time.current
    data = read(provider)
    record(data, observed_at)
  rescue Retail::Client::Failure, ActiveRecord::RecordInvalid
    # Scheduled checks share a failed page until the next run. Catalog jobs call
    # read directly and can retry a temporary outage before checkpointing it.
    @flyers[flyer_url] ||= {} if provider.respond_to?(:entries)
    fail_check(:unavailable)
  end

  def record(data, observed_at)
    @listing.with_lock do
      return fail_check(:ambiguous) unless compatible?(data) && data[:price]

      @listing.item_prices.create!(data[:price].slice(*ItemPrice::FIELDS).merge(checked_at: observed_at))
      @listing.update!(failed_at: nil, failure: nil)
      :verified
    end
  end

  def read(provider)
    url = @listing.source_url
    return provider.read(url) unless provider.respond_to?(:entries)

    rows = @flyers[flyer_url] ||= load_flyer(provider, flyer_url)
    rows.fetch(url) { raise Retail::Client::Missing }
  end

  def load_flyer(provider, base)
    provider.entries(base).reject { |entry| entry[:excluded] }.index_by { |entry| entry[:source_url] }
  rescue Retail::Client::Missing
    {}
  end

  def compatible?(data)
    return false unless data[:external_id] == @listing.external_id

    Retail::Match.new(@listing.store, data).call(include_suggestions: false)[:matched_id] == @listing.item_id
  end

  private :load_flyer

  private

  def flyer_url
    @listing.source_url.split("#").first
  end

  def fail_check(reason)
    @listing.with_lock do
      failure = @listing.failure == "ambiguous" ? "ambiguous" : reason.to_s
      @listing.update_columns(failed_at: Time.current, failure: failure)
    end
    reason
  end
end
