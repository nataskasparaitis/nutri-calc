# frozen_string_literal: true

class Pricing::Quote
  include Interactor::Initializer

  initialize_with_keyword_params :price, :packs, :at, :cards, :coupons

  def run
    return unless price && price.current?(at)

    return if !eligible? && price.promotion_only?

    amount = eligible? ? promotional_total : regular_total
    return if amount.nil?

    {
      promotion: promotion?(amount),
      packs: packs, total_cents: amount, savings_cents: regular_total && regular_total - amount,
      conditions: price.attributes.slice(*ItemPrice::CONDITIONS.map(&:to_s)).compact,
      checked_at: price.checked_at, valid_until: price.valid_until
    }
  end

  private

  def promotion?(amount)
    return amount < regular_total if regular_total

    price.discount_price_cents.present? || (price.promotion_only? && price.valid_until.present?)
  end

  def eligible?
    price.offer_active?(at) && (!price.loyalty || cards.include?(price.loyalty)) &&
      (!price.coupon || coupons.include?(price.coupon))
  end

  def regular_total
    price.price_cents && price.price_cents * packs
  end

  def promotional_total
    eligible = [ price.limit_packs || packs, packs ].min
    if price.buy
      # Multibuys apply to complete groups only. Never combine with a second markdown.
      free = eligible.div(price.buy) * (price.buy - price.pay)
      return price.price_cents && (packs - free) * price.price_cents
    end

    offer = price.discount_price_cents || price.advertised_price_cents
    return regular_total unless offer
    return if eligible < packs && !price.price_cents

    eligible * offer + (packs - eligible) * price.price_cents.to_i
  end
end
