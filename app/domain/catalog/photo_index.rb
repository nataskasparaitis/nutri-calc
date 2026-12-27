# frozen_string_literal: true

# The URL key is a durable checkpoint. Rerunning skips successful downloads,
# including ones already completed by an import.
class Catalog::PhotoIndex
  def self.call(apply:)
    urls = Item.active.where.not(image_url: nil).distinct.pluck(:image_url)
    approved = urls.select { |url| Catalog::Photos.allowed?(url) }
    cached = CatalogPhoto.pluck(:url_key).to_set
    pending = approved.reject { |url| cached.include?(CatalogPhoto.key(url)) }
    puts JSON.generate(pending: pending.size, cached: approved.size - pending.size, unsupported: urls.size - approved.size)
    return unless apply && pending.any?

    groups = pending.group_by { |url| URI(url).host }.sort_by { |_, rows| -rows.size }
    groups.each_slice(3) do |batch|
      workers = batch.map do |host, rows|
        Thread.new do
          Rails.application.executor.wrap do
            Retail::Client.with_session { new(host, rows).run }
          end
        end
      end
      workers.each(&:value)
    end
  end

  def initialize(host, rows)
    @host = host
    @rows = rows
    @photos = Catalog::Photos.new(write: true)
    @indexed = @failed = 0
  end

  def run
    consecutive = 0
    @rows.each do |url|
      if @photos.fetch(url)
        @indexed += 1
        consecutive = 0
      else
        @failed += 1
        consecutive += 1
      end
      break if @photos.blocked? || consecutive >= 8

      progress if (@indexed + @failed) % 100 == 1
    end
    progress
  end

  private

  def progress
    puts JSON.generate(host: @host, total: @rows.size, indexed: @indexed, failed: @failed,
      remaining: @rows.size - @indexed - @failed, blocked: @photos.blocked?)
    $stdout.flush
  end
end
