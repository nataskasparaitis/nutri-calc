# frozen_string_literal: true

# There is one catalog-wide backfill. Keep its latest snapshot small enough
# to poll without reading food URLs, image data or the retry queue.
class PhotoIndexRun < ApplicationRecord
  class Busy < StandardError; end
  class Replaced < StandardError; end

  def self.current
    find_by(id: 1)
  end

  def self.start!(stores, unsupported)
    run = find_or_create_by!(id: 1) { |row| row.stores = {} }
    run.with_lock do
      raise Busy if run.active?

      PhotoIndexFailure.delete_all
      run.update!(state: "running", lease: SecureRandom.uuid, retrying: false, stores: stores, unsupported: unsupported)
      run.lease
    end
  end

  def queue!
    with_lock do
      raise Busy if active? || !PhotoIndexFailure.exists?

      stores.each_value do |row|
        row.delete("started")
        row["retry_total"] = row["failed"]
        row["retried"] = 0
      end
      update!(state: "queued", lease: SecureRandom.uuid, retrying: true)
      lease
    end
  end

  def claim!(token)
    with_lock do
      raise Replaced unless lease == token && state == "queued"

      update!(state: "running")
    end
  end

  def checkpoint!(token)
    with_lock do
      raise Replaced unless lease == token && state == "running"

      yield
      self.updated_at = Time.current
      save!
    end
  end

  def finish!(token, result)
    checkpoint!(token) do
      self.state = result
      self.lease = nil
    end
  end

  def active?
    %w[queued running].include?(state) && updated_at >= 10.minutes.ago
  end

  def details
    status = lease && !active? ? "interrupted" : state
    { state: status, retrying: retrying, unsupported: unsupported,
      eta_seconds: (stores.values.filter_map { |row| estimate(row) }.max if status == "running"),
      stores: stores.map { |source, counts| counts.except("started", "cached").merge("source" => source) } }
  end

  private

  # Store downloads run concurrently, so use the longest active store estimate.
  def estimate(row)
    return if !row["started"] || row["blocked"]

    done = retrying? ? row["retried"] : row["indexed"] + row["failed"] - row["cached"]
    left = retrying? ? row["retry_total"] - done : row["total"] - row["indexed"] - row["failed"]
    return if done < 10 || left <= 0

    ((updated_at.to_f - row["started"]) * left / (done - 1)).ceil
  end
end
