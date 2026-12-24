# frozen_string_literal: true

class RetailPreviewJob < ApplicationJob
  def perform(id)
    batch = RetailImport.find_by(id: id)
    return unless batch && RetailImport.where(id: id, state: "queued").update_all(state: "running") == 1

    unless batch.user.admin? && batch.valid?
      batch.update_columns(state: "cancelled", complete: false)
      return
    end

    discover(batch) unless batch.import_rows.exists?
    batch.import_rows.where(state: %w[pending failed]).find_each { |row| preview(batch, row) }
    batch.update!(state: "ready")
  end

  private

  def discover(batch)
    provider = batch.provider
    return preview_offers(batch) if provider.respond_to?(:entries)

    result = if provider.product?(batch.url)
      { urls: [ batch.url ], complete: true }
    else
      Retail::Discover.new(provider).call(batch.url, limit: batch.max_products)
    end
    batch.transaction do
      batch.update!(complete: result[:complete])
      result[:urls].each { |url| batch.import_rows.create!(url: url) }
    end
  end

  def preview_offers(batch)
    rows = batch.provider.entries(batch.url)
    batch.transaction do
      batch.update!(complete: rows.any? && rows.size <= batch.max_products)
      rows.first(batch.max_products).each do |data|
        row = batch.import_rows.build(url: data.fetch(:source_url))
        if data[:excluded]
          row.update!(proposal: data, state: "excluded")
        else
          save_preview(batch, row, data)
        end
      end
    end
  rescue Retail::Client::Failure
    batch.update!(complete: false)
  end

  def preview(batch, row)
    save_preview(batch, row, batch.provider.read(row.url))
  rescue Retail::Client::Failure
    row.update!(state: "failed")
  end

  def save_preview(batch, row, data)
    evidence = Retail::Match.new(batch.store, data).call
    row.update!(proposal: data, state: "preview", evidence: evidence)
  end
end
