# frozen_string_literal: true

class RetailPreviewJob < ApplicationJob
  around_perform { |_job, work| Retail::Client.with_session(&work) }

  def perform(id)
    @heartbeat = Time.current.floor(6)
    return unless RetailImport.where(id: id, state: "queued").update_all(state: "running", updated_at: @heartbeat) == 1

    batch = RetailImport.find(id)

    unless batch.user.admin? && batch.valid?
      batch.update_columns(state: "cancelled", complete: false)
      return
    end

    discover(batch) unless batch.import_rows.exists?
    batch.import_rows.where(state: %w[pending failed]).find_each { |row| preview(batch, row) }
    persist(batch) { batch.update!(state: "ready") }
  rescue ActiveRecord::StaleObjectError
    # Another worker reclaimed this batch while this worker was waiting on I/O.
    nil
  rescue StandardError
    RetailImport.where(id: id, state: "running", updated_at: @heartbeat).update_all(state: "failed")
    raise
  end

  private

  def persist(batch)
    batch.with_lock do
      unless batch.state == "running" && batch.updated_at == @heartbeat
        raise ActiveRecord::StaleObjectError.new(batch, "refresh")
      end

      yield
      batch.touch
      @heartbeat = batch.updated_at
    end
  end

  def discover(batch)
    provider = batch.provider
    return preview_offers(batch) if provider.respond_to?(:entries)

    result = if provider.product?(batch.url)
      { urls: [ batch.url ], complete: true }
    else
      Retail::Discover.new(provider).call(batch.url, limit: batch.max_products)
    end
    persist(batch) do
      batch.update!(complete: result[:complete])
      result[:urls].each { |url| batch.import_rows.create!(url: url) }
    end
  end

  def preview_offers(batch)
    rows = batch.provider.entries(batch.url)
    offers = rows.first(batch.max_products).map { |data| [ data, fingerprint(data) ] }
    persist(batch) do
      batch.update!(complete: rows.any? && rows.size <= batch.max_products)
      offers.each do |data, photo|
        row = batch.import_rows.build(url: data.fetch(:source_url))
        if data[:excluded]
          row.update!(proposal: data, state: "excluded")
        else
          save_preview(batch, row, data, photo)
        end
      end
    end
  rescue Retail::Client::Failure
    persist(batch) { batch.update!(complete: false) }
  end

  def preview(batch, row)
    data = batch.provider.read(row.url)
    photo = fingerprint(data)
    persist(batch) { save_preview(batch, row, data, photo) }
  rescue Retail::Client::Failure
    persist(batch) { row.update!(state: "failed") }
  end

  def fingerprint(data)
    @photos ||= Catalog::Photos.new(write: false)
    @photos.fetch(data[:image_url]) unless data[:excluded]
  end

  def save_preview(batch, row, data, photo)
    @duplicates ||= Catalog::Duplicates.new
    evidence = Retail::Match.new(batch.store, data.merge(fingerprint: photo)).call(duplicates: @duplicates)
    row.update!(proposal: data, state: "preview", evidence: evidence)
  end
end
