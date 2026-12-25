# frozen_string_literal: true

class RefreshPricesJob < ApplicationJob
  around_perform { |_job, work| Retail::Client.with_session(&work) }

  def perform(store_id)
    store = Store.find(store_id)
    return unless reserve(store)

    scope = StoreItem.confirmed.where(store: store).order(:id)
    plan = Retail::RefreshPlan.new(scope.count)
    rows = scope.where("store_items.id > ?", store.refresh_cursor).limit(plan.batch_size + 1).to_a
    results = refresh(rows.first(plan.batch_size))
    status = { refresh_cursor: (results.size < rows.size ? rows[results.size - 1].id : 0),
      next_check_at: plan.next_check(Time.current) }
    status[:last_failure_at] = Time.current unless results.all?(:verified)
    status[:last_success_at] = Time.current if results.include?(:verified)
    store.update!(status)
  end

  private

  def refresh(listings)
    flyers = {}
    deadline = 10.minutes.from_now
    results = []
    listings.each do |listing|
      results << Retail::Refresh.new(listing, flyers: flyers).call
      break if Time.current >= deadline
    end
    results
  end

  def reserve(store)
    store.with_lock do
      now = Time.current.in_time_zone("Vilnius")
      return false unless Retail::Sources.for(store)
      return false if CatalogRun.exists?(store: store, state: %w[queued running])
      return false if store.next_check_at && store.next_check_at > now

      # A crashed worker releases its reservation after the bounded I/O budget.
      store.update!(last_attempt_at: now, next_check_at: now + 30.minutes)
    end
  end
end
