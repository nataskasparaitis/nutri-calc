# frozen_string_literal: true

# Each host has a separate worker. Only the short counter update takes the
# shared lock. The corresponding failure key changes in the same transaction.
class Catalog::PhotoProgress
  def initialize(token, source)
    @run = PhotoIndexRun.current
    @token = token
    @source = source
  end

  def record(key, outcome, blocked)
    @run.checkpoint!(@token) do
      row = @run.stores.fetch(@source)
      row["started"] ||= Time.current.to_i
      row["cached"] ||= row["indexed"]
      row["blocked"] = blocked
      if @run.retrying?
        row["retried"] += 1
        next if outcome == :failed

        PhotoIndexFailure.where(url_key: key).delete_all
        row["failed"] -= 1
      elsif outcome == :failed
        PhotoIndexFailure.create!(url_key: key, source: @source)
        row["failed"] += 1
      end
      row["indexed"] += 1 if outcome == :indexed
      row["total"] -= 1 if outcome == :removed
    end
  end
end
