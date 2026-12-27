# frozen_string_literal: true

class Shopping::Checkout
  class Changed < StandardError; end

  def initialize(list, shopper)
    @list = list
    @shopper = shopper
  end

  def summary
    rows = selection.pluck(:id, :updated_at)
    { count: rows.size, revision: revision(rows) }
  end

  def complete!(expected)
    GroceryTrip.transaction do
      @list.grocery_members.accepted.lock.find_by!(user: @shopper) unless @list.user_id == @shopper.id
      rows = selection.lock.pluck(:id, :updated_at)
      raise Changed if rows.empty? || revision(rows) != expected

      trip = @list.grocery_trips.create!(buyer: @shopper, item_count: rows.size)
      # Move exactly the locked rows, including items outside the shopper's current page.
      @list.grocery_items.where(id: rows.map(&:first)).update_all(grocery_trip_id: trip.id, updated_at: Time.current)
      trip
    end
  end

  private

  def selection
    @list.grocery_items.where(purchased: true, checked_by: @shopper).order(:id)
  end

  def revision(rows)
    Digest::SHA256.hexdigest(rows.map { |id, time| "#{id}:#{time.utc.iso8601(6)}" }.join(","))
  end
end
