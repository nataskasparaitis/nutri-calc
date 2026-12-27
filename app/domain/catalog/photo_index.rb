# frozen_string_literal: true

# Only this task builds the full work list. The dashboard reads a small,
# durable snapshot and retries resolve only the failed keys against live foods.
class Catalog::PhotoIndex
  SOURCES = {
    "rimibaltic-res.cloudinary.com" => "rimi", "cdn.barbora.lt" => "barbora",
    "client.lastmile-delivery.pickitoo.app" => "lastmile", "offers.maxima.lt" => "maxima",
    "iki.lt" => "iki", "www.lidl.lt" => "lidl"
  }.freeze

  def self.call(apply:)
    urls = active_urls
    approved = urls.select { |url| Catalog::Photos.allowed?(url) }
    unsupported = urls.size - approved.size
    cached = CatalogPhoto.pluck(:url_key).to_set
    pending = approved.reject { |url| cached.include?(CatalogPhoto.key(url)) }
    puts JSON.generate(pending: pending.size, cached: approved.size - pending.size, unsupported: unsupported)
    return unless apply

    groups = pending.group_by { |url| URI(url).host }
    stores = approved.group_by { |url| URI(url).host }.to_h do |host, rows|
      [ SOURCES.fetch(host), { total: rows.size, indexed: rows.size - groups.fetch(host, []).size, failed: 0, blocked: false } ]
    end
    token = PhotoIndexRun.start!(stores, unsupported)
    process(groups, token)
  end

  def self.retry_failed(token)
    failures = PhotoIndexFailure.pluck(:url_key, :source).to_h
    groups = active_urls.filter_map do |url|
      url if Catalog::Photos.allowed?(url) && failures.delete(CatalogPhoto.key(url))
    end.group_by { |url| URI(url).host }
    failures.each { |key, source| Catalog::PhotoProgress.new(token, source).record(key, :removed, false) }
    process(groups, token)
  end

  def self.active_urls
    Item.active.where.not(image_url: nil).distinct.pluck(:image_url)
  end

  def self.process(groups, token)
    groups.sort_by { |_, rows| -rows.size }.each_slice(3) do |batch|
      workers = batch.map do |host, rows|
        Thread.new do
          # The parent observes worker errors through Thread#value below.
          Thread.current.report_on_exception = false
          Rails.application.executor.wrap do
            work(host, rows, token)
          end
        end
      end
      workers.each(&:value)
    end
    PhotoIndexRun.current.finish!(token, "completed")
  rescue StandardError
    PhotoIndexRun.current.finish!(token, "interrupted")
    raise
  end

  def self.work(host, rows, token)
    Retail::Client.with_session do
      progress = Catalog::PhotoProgress.new(token, SOURCES.fetch(host))
      Catalog::PhotoWorker.new(host, rows, progress).run
    end
  end
end
