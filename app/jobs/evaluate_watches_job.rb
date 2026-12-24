# frozen_string_literal: true

class EvaluateWatchesJob < ApplicationJob
  def perform(price_id)
    price = ItemPrice.latest.find_by(id: price_id)
    return unless price && price.store_item.item && !price.store_item.item.deleted_at?

    listing = price.store_item
    return if listing.failure == "ambiguous"

    groups = Alternative.where(item_id: listing.item_id).select(:alternative_group_id)
    scope = PriceWatch.where(item_id: listing.item_id).or(PriceWatch.where(alternative_group_id: groups))
    scope.where(paused: false, store_id: [ nil, listing.store_id ], area: [ nil, "", listing.store.area ]).find_each do |watch|
      Pricing::Notify.new(watch, price).call
    end
  end
end
