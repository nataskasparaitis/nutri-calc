# frozen_string_literal: true

class Shopping::Allocation
  class TooLarge < StandardError; end

  MAX_STEPS = 100_000

  def initialize
    @steps = 0
  end

  def solve(groups)
    remaining = groups.values.flatten.tally
    plans = [ Shopping::Plan.new ]
    missing = []
    groups.sort_by { |_, packs| packs.size }.each do |lines, packs|
      packs.each { |pack| remaining[pack] -= 1 }
      candidates = fill(plans, lines, packs, remaining)
      if candidates.empty?
        missing.concat(lines.map(&:id))
      else
        plans = candidates
      end
    end

    best = plans.min_by { |plan| [ plan.total, plan.stores.size ] }
    { purchases: best.purchases, missing_ids: missing, total_cents: (best.total if missing.empty?) }
  end

  private

  def fill(plans, lines, packs, remaining)
    states = {}
    plans.each { |plan| keep(states, 0, plan, remaining, packs) }
    packs.each_with_index do |pack, index|
      needed = pack.required(lines)
      next unless needed

      pending = packs.drop(index + 1)
      previous = states
      states = {}
      previous.each do |(filled, _), plan|
        keep(states, filled, plan, remaining, pending)
        plan.portions(pack, (1 - filled) * needed) do |amount|
          @steps += 1
          raise TooLarge if @steps > MAX_STEPS

          candidate = plan.add(pack, amount)
          keep(states, filled + amount / needed, candidate, remaining, pending) if candidate
        end
      end
    end
    states.filter_map { |(filled, _), plan| plan if filled == 1 }
  end

  # Only discard a plan when all future lines would see the same offer limits.
  def keep(states, filled, plan, remaining, pending)
    key = [ filled, plan.stores, plan.shared(remaining, pending) ]
    states[key] = plan unless states[key] && states[key].total <= plan.total
  end
end
