# frozen_string_literal: true

class Api::V1::ComparisonsController < Api::V1::CatalogController
  def show
    respond(market.compare(Item.active.find(food_id(:id))))
  end

  private

  def market
    stores = Store.where(enabled: true)
    stores = stores.where(id: food_id(:store_id)) if params.key?(:store_id)
    stores = stores.where(area: params.expect(:area)) if params.key?(:area)
    if params.key?(:channel)
      channel = params.expect(:channel)
      stores = stores.where(source: Store::SOURCES.select { |_, info| info[1] == channel }.keys)
    end
    Pricing::Market.new(stores, quote_options)
  end
end
