# frozen_string_literal: true

class Api::V1::RetailController < Api::V1::CatalogController
  before_action :require_admin

  def matches
    store = Store.find(food_id(:store_id))
    data = params.permit(:external_id, :name, :brand, :variant, :barcode, *HasPackage::FIELDS, *Item::NUTRIENTS)
    params.expect(:external_id)
    respond({ match: Retail::Match.new(store, data.to_h).call })
  end

  def validate_link
    store = Store.find(food_id(:store_id))
    supported = store.source == "rimi" && Retail::Rimi.allowed?(params.expect(:url))
    respond({ store: store.details, supported: supported })
  end
end
