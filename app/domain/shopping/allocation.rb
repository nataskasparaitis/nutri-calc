# Dynamic programming by fraction of a requirement already supplied and
# exact set of stores visited. Keep ties across store sets until the end.
class Shopping::Allocation
  class TooLarge < StandardError; end

  MAX_STEPS = 100_000

  def initialize
    @steps = 0
  end

  def choices(lines, packs)
    states = { [ 0, [] ] => [] }
    packs.each do |pack|
      needed = pack.required(lines)
      next unless needed

      previous = states.dup
      previous.each do |(filled, stores), purchases|
        remaining = ((1 - filled) * needed).ceil
        1.upto(remaining) do |count|
          step!
          quote = pack.quote(count)
          next unless quote

          fraction = [ 1, filled + count / needed ].min
          key = [ fraction, (stores | [ quote[:store_id] ]).sort ]
          keep(states, key, purchases + [ quote ])
        end
      end
    end
    states.filter_map { |(fraction, _), purchases| purchases if fraction == 1 }
  end

  def combine(groups)
    plans = { [] => [] }
    groups.each do |choices|
      next_plans = {}
      plans.each_value do |purchases|
        choices.each do |option|
          step!
          combined = purchases + option
          keep(next_plans, combined.pluck(:store_id).uniq.sort, combined)
        end
      end
      plans = next_plans
    end
    plans.values.min_by { |plan| [ total(plan), plan.pluck(:store_id).uniq.length ] }
  end

  def total(plan)
    plan.sum { |purchase| purchase[:total_cents] }
  end

  private

  def keep(states, key, purchases)
    states[key] = purchases unless states[key] && total(states[key]) <= total(purchases)
  end

  def step!
    @steps += 1
    raise TooLarge if @steps > MAX_STEPS
  end
end
