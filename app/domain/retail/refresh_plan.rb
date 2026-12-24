# frozen_string_literal: true

class Retail::RefreshPlan
  INTERVAL = 15.minutes
  MAX_BATCH = 100
  # Aim for two passes per freshness window to leave room for retries.
  SLOTS = ItemPrice::MAX_AGE.to_i / INTERVAL.to_i

  def initialize(count)
    @count = count
  end

  def batch_size
    (@count * 2).ceildiv(SLOTS).clamp(25, MAX_BATCH)
  end

  def details
    capacity = MAX_BATCH * SLOTS
    { listings: @count, batch_size: batch_size, interval_minutes: INTERVAL.in_minutes,
      maximum_per_window: capacity, over_capacity: @count > capacity }
  end

  def next_check(at)
    Time.at((at.to_i.div(INTERVAL.to_i) + 1) * INTERVAL.to_i).in_time_zone("Vilnius")
  end
end
