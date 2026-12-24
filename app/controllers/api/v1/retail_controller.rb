# frozen_string_literal: true

class Api::V1::RetailController < Api::V1::CatalogController
  before_action :require_admin

  def lastmile
    store = Store.find(food_id(:store_id))
    row = params.permit(:seller, :branch, :area, :available, :price_cents).to_h.symbolize_keys
    respond({ supported: false, reason: Retail::Lastmile.inspect_row(store, row) })
  end

  def status
    store = Store.find(food_id(:id))
    fields = store.attributes.slice("last_attempt_at", "last_success_at", "last_failure_at", "next_check_at")
    plan = Retail::RefreshPlan.new(StoreItem.confirmed.where(store: store).count)
    respond({ store: store.details, refresh: fields, capacity: plan.details, stale_after_hours: ItemPrice::MAX_AGE.in_hours })
  end

  def matches
    store = Store.find(food_id(:store_id))
    data = params.permit(:external_id, :name, :brand, :variant, :barcode, *HasPackage::FIELDS, *Item::NUTRIENTS)
    params.expect(:external_id)
    respond({ match: Retail::Match.new(store, data.to_h).call })
  end

  def validate_link
    store = Store.find(food_id(:store_id))
    supported = Retail::Sources.for(store).try(:allowed?, params.expect(:url)) == true
    respond({ store: store.details, supported: supported })
  end
end
