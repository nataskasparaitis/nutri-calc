# frozen_string_literal: true

class Catalog::PhotoWorker
  def initialize(host, rows, progress)
    @host = host
    @rows = rows
    @progress = progress
    @photos = Catalog::Photos.new(write: true)
    @indexed = @failed = 0
  end

  def run
    consecutive = 0
    @rows.each do |url|
      if @photos.fetch(url)
        @indexed += 1
        consecutive = 0
        outcome = :indexed
      else
        @failed += 1
        consecutive += 1
        outcome = :failed
      end
      @progress.record(CatalogPhoto.key(url), outcome, @photos.blocked?)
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
