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

    base = url.split("#").first
    rows = @flyers[base] ||= load_flyer(provider, base)
    rows.fetch(url) { raise Retail::Client::Failure }
  end

  def load_flyer(provider, base)
    provider.entries(base).reject { |entry| entry[:excluded] }.index_by { |entry| entry[:source_url] }
  rescue Retail::Client::Blocked
    raise
  rescue Retail::Client::Failure
    {}
  end

  def compatible?(data)
    return false unless data[:external_id] == @listing.external_id

    Retail::Match.new(@listing.store, data).call[:matched_id] == @listing.item_id
  end

  private :load_flyer

  private

  def fail_check(reason)
    @listing.with_lock do
      failure = @listing.failure == "ambiguous" ? "ambiguous" : reason.to_s
      @listing.update_columns(failed_at: Time.current, failure: failure)
    end
    reason
  end
end
