# frozen_string_literal: true

class RetailPreviewJob < ApplicationJob
  def perform(id)
    batch = RetailImport.find(id)
    return unless batch.user.admin? && batch.valid?
    return unless RetailImport.where(id: id, state: "queued").update_all(state: "running") == 1

    discover(batch) unless batch.import_rows.exists?
    batch.import_rows.where(state: %w[pending failed]).find_each { |row| preview(batch, row) }
    batch.update!(state: "ready")
  end

  private

  def discover(batch)
    provider = batch.provider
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

  def preview(batch, row)
    data = batch.provider.read(row.url)
    evidence = Retail::Match.new(batch.store, data).call
    row.update!(proposal: data, state: "preview", evidence: evidence)
  rescue Retail::Client::Failure
    row.update!(state: "failed")
  end
end
