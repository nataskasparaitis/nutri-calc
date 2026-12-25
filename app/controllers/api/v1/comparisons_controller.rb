# frozen_string_literal: true

class Api::V1::ComparisonsController < Api::V1::CatalogController
  def alternatives
    group = AlternativeGroup.find(food_id(:id))
    filters = params.permit(:brand, :discounts_only).to_h.symbolize_keys
    filters[:minimum_protein] = positive_amount(:minimum_protein) if params.key?(:minimum_protein)
    filters[:maximum_price] = positive_amount(:maximum_price) if params.key?(:maximum_price)
    filters[:protein_cost] = params[:rank] == "protein_cost"
    results = Pricing::Alternatives.new(group, market).call(filters)
    page = Paginate.for(scope: results, page: params[:page], per_page: params[:per_page])
    respond({ offers: page[:records], pagination: page[:pagination], unit: group.unit })
  end

  def show
    respond(market.compare(Item.active.find(food_id(:id))))
  end

  private

  def market
    stores = Store.where(enabled: true)
    stores = stores.where(id: food_id(:store_id)) if params.key?(:store_id)
    stores = stores.where(id: food_ids(:store_ids)) if params.key?(:store_ids)
    stores = stores.where(area: params.expect(:area)) if params.key?(:area)
    if params.key?(:channel)
      channel = params.expect(:channel)
      stores = stores.where(source: Store::SOURCES.select { |_, info| info[1] == channel }.keys)
    end
    Pricing::Market.new(stores, quote_options)
  end
end
