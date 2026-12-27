# frozen_string_literal: true

# Perform network I/O outside transactions. Commit each outcome and its catalog
# writes together, so replay after a crash cannot double-publish a listing.
class Catalog::Runner
  def initialize(run, work)
    @run = run
    @work = work
  end

  def call
    @token = @run.claim!
    @run.checkpoint!(@token) { }
    Retail::Client.with_session do
      discover unless @run.discovered
      @run.entries.where(outcome: "pending").find_each(batch_size: 100) { |entry| process(entry) }
      finish
    end
  rescue CatalogRun::Interrupted
    nil
  rescue Retail::Client::Blocked
    stop("retailer_blocked")
  rescue Retail::Client::Failure
    stop("discovery_failed")
  rescue CatalogRun::Conflict
    stop("permission_changed")
  rescue StandardError
    stop("worker_error")
    raise
  end

  private

  def discover
    @work.discover do |batch|
      @run.checkpoint!(@token) do
        @run.entries.insert_all(batch.map { |data| { external_id: data.fetch(:external_id), payload: data } })
      end
    end
    @run.checkpoint!(@token) { @run.discovered = true }
  end

  def process(entry)
    action = fetch(entry)
    @run.checkpoint!(@token) { entry.update!(outcome: action.call) }
  end

  def fetch(entry)
    attempts = 0
    begin
      attempts += 1
      @work.prepare(entry.payload.deep_symbolize_keys) { |name| entry.payload["name"] = name }
    rescue Retail::Client::Missing
      -> { "unavailable" }
    rescue Retail::Client::Blocked
      raise
    rescue Retail::Client::Failure
      return -> { "failed" } if attempts == 3

      sleep(2**attempts)
      retry
    end
  end

  def finish
    if @run.entries.exists?(outcome: "failed")
      stop("incomplete")
    else
      @run.checkpoint!(@token) { @run.assign_attributes(state: "completed", lease: nil) }
    end
  end

  def stop(reason)
    @run.reload.with_lock do
      if @run.state == "running" && @run.lease == @token
        @run.update!(state: "paused", failure: reason, lease: nil)
      end
    end
  end
end
