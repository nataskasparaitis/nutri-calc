# frozen_string_literal: true

class CatalogRun < ApplicationRecord
  class Conflict < StandardError; end
  class Interrupted < StandardError; end

  OPERATIONS = %w[import refresh_prices refresh_products recover_nutrition find_nutrition].freeze
  belongs_to :store
  belongs_to :user, optional: true
  has_many :entries, class_name: "CatalogEntry"
  validates :operation, inclusion: { in: OPERATIONS }

  def self.reserve!(store:, user:, operation:, dry_run: true)
    store.with_lock do
      raise Conflict unless user.admin? && store.area.blank? && Retail::Sources.for(store)
      raise Conflict if where(store: store, state: %w[queued running paused]).exists?

      create!(store: store, user: user, operation: operation, dry_run: dry_run)
    end
  end

  def claim!
    with_lock do
      raise Interrupted unless state == "queued"

      update!(state: "running", lease: SecureRandom.uuid)
      lease
    end
  end

  # A paused or reclaimed worker may finish its request but cannot publish.
  def checkpoint!(token)
    with_lock do
      raise Interrupted unless state == "running" && lease == token
      # Serialize only the short publication transaction across store workers.
      # Take the lock before MySQL establishes its consistent read snapshot.
      Store.order(:id).lock.first if operation == "import"
      raise Conflict unless user&.admin? && store.enabled?

      self.elapsed_ms += ((Time.current - updated_at) * 1000).round.clamp(0, 600_000)
      yield
      self.updated_at = Time.current
      save!
    end
  end

  def pause!
    with_lock do
      raise Conflict unless %w[queued running].include?(state)

      update!(state: "paused", lease: nil)
    end
  end

  def cancel!
    with_lock do
      raise Conflict unless resumable?

      update!(state: "cancelled", lease: nil)
    end
  end

  def resumable?
    state == "paused" || (%w[running queued].include?(state) && updated_at < 10.minutes.ago)
  end

  def resume!
    with_lock do
      raise Conflict unless resumable?

      entries.where(outcome: "failed").update_all(outcome: "pending")
      update!(state: "queued", lease: nil, failure: nil)
    end
  end

  def details
    counts = entries.group(:outcome).count
    total = counts.values.sum
    remaining = counts.fetch("pending", 0)
    done = total - remaining
    eta = (elapsed_ms * remaining / 1000.0 / done).ceil if discovered && done.positive?
    attributes.slice("id", "state", "operation", "dry_run", "failure", "discovered", "updated_at").merge(
      "source" => store.source, "total" => total, "done" => done, "counts" => counts,
      "eta_seconds" => eta, "resumable" => resumable?
    )
  end
end
