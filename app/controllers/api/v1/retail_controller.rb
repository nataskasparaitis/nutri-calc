# frozen_string_literal: true

class Api::V1::RetailController < Api::V1::CatalogController
  before_action :require_admin

  def status
    store = Store.find(food_id(:id))
    fields = store.attributes.slice("last_attempt_at", "last_success_at", "last_failure_at", "next_check_at")
    scope = StoreItem.confirmed.where(store: store).order(:id)
    page = Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
    listings = page[:records]
    prices = ItemPrice.latest.where(store_item_id: listings.map(&:id)).index_by(&:store_item_id)
    now = Time.current
    rows = listings.map do |listing|
      price = prices[listing.id]
      listing.details.merge(failure: listing.failure, failed_at: listing.failed_at, price: price&.details(now))
    end
    plan = Retail::RefreshPlan.new(scope.count)
    respond({
      store: store.details, refresh: fields, capacity: plan.details, stale_after_hours: ItemPrice::MAX_AGE.in_hours,
      listings: rows, pagination: page[:pagination]
    })
  end

  def matches
    store = Store.find(food_id(:store_id))
    data = params.permit(:external_id, :name, :brand, :variant, :barcode, *HasPackage::FIELDS, *Item::LABEL_FIELDS)
    params.expect(:external_id)
    respond({ match: Retail::Match.new(store, data.to_h).call })
  end

  def validate_link
    store = Store.find(food_id(:store_id))
    supported = Retail::Sources.for(store).try(:allowed?, params.expect(:url)) == true
    respond({ store: store.details, supported: supported })
  end
end
