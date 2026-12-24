# frozen_string_literal: true

class Retail::Refresh
  def initialize(listing)
    @listing = listing
  end

  def call
    provider = Retail::Sources.for(@listing.store)
    return :unsupported unless provider && provider.allowed?(@listing.source_url)

    observed_at = Time.current
    data = provider.read(@listing.source_url)
    @listing.with_lock do
      return fail_check(:ambiguous) unless compatible?(data) && data[:price]

      @listing.item_prices.create!(data[:price].slice(*ItemPrice::FIELDS).merge(checked_at: observed_at))
      @listing.update!(failed_at: nil, failure: nil)
      :verified
    end
  rescue Retail::Client::Failure, ActiveRecord::RecordInvalid
    fail_check(:unavailable)
  end

  private

  def compatible?(data)
    return false unless data[:external_id] == @listing.external_id

    Retail::Match.new(@listing.store, data).call[:matched_id] == @listing.item_id
  end

  def fail_check(reason)
    @listing.with_lock do
      failure = @listing.failure == "ambiguous" ? "ambiguous" : reason.to_s
      @listing.update_columns(failed_at: Time.current, failure: failure)
    end
    reason
  end
end
