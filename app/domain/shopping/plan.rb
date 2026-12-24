# frozen_string_literal: true

class Shopping::Plan
  attr_reader :total, :stores

  def initialize(amounts = {}, quotes = {})
    @amounts = amounts
    @quotes = quotes
    @total = purchases.sum { |quote| quote[:total_cents] }
    @stores = purchases.pluck(:store_id).uniq.sort
  end

  def purchases
    @quotes.values
  end

  def shared(remaining, pending)
    @amounts.select { |pack, _| remaining.fetch(pack).positive? || pending.include?(pack) }
  end

  def portions(pack, needed)
    used = @amounts.fetch(pack, 0)
    # First consume any remainder of a pack already in the basket.
    used.ceil.upto((used + needed).ceil) do |count|
      amount = [ count - used, needed ].min
      yield amount if amount.positive?
    end
  end

  def add(pack, amount)
    combined = @amounts.fetch(pack, 0) + amount
    quote = pack.quote(combined.ceil)
    return unless quote

    self.class.new(@amounts.merge(pack => combined), @quotes.merge(pack => quote))
  end
end
