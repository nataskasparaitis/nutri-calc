# frozen_string_literal: true

class RefreshPricesJob < ApplicationJob
  BATCH_SIZE = 25

  def perform(store_id)
    store = Store.find(store_id)
    return unless reserve(store)

    listings = StoreItem.confirmed.where(store: store).where("store_items.id > ?", store.refresh_cursor)
      .order(:id).limit(BATCH_SIZE).to_a
    results = listings.map { |listing| Retail::Refresh.new(listing).call }
    status = { refresh_cursor: listings.size == BATCH_SIZE ? listings.last.id : 0 }
    status[:last_failure_at] = Time.current unless results.all?(:verified)
    status[:last_success_at] = Time.current if results.include?(:verified)
    store.update!(status)
  end

  private

  def reserve(store)
    store.with_lock do
      now = Time.current.in_time_zone("Vilnius")
      return false unless Retail::Sources.for(store)
      return false if store.next_check_at && store.next_check_at > now

      # A full batch takes at most 25 x 3 bounded requests. Reserve before doing I/O.
      store.update!(last_attempt_at: now, next_check_at: now + 1.hour)
    end
  end
end
