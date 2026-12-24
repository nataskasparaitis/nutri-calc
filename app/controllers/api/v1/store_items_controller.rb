# frozen_string_literal: true

class Api::V1::StoreItemsController < Api::V1::CatalogController
  before_action :require_admin, only: %i[create refresh]
  rescue_from ActiveRecord::RecordNotUnique, with: :conflict

  def refresh
    listing = StoreItem.confirmed.where(store_id: food_id(:store_id)).find(food_id(:id))
    result = Retail::Refresh.new(listing).call
    respond({ outcome: result, failed_at: listing.failed_at, failure: listing.failure })
  end

  def trend
    listing = StoreItem.confirmed.find(food_id(:id))
    respond(Pricing::Trend.new(listing, quote_options).call)
  end

  def quote
    listing = StoreItem.confirmed.find(food_id(:id))
    price = listing.item_prices.order(checked_at: :desc).first
    result = Pricing::Quote.for(price: price, **quote_options)
    result[:eur_per] = Pricing::UnitPrice.for(listing, result) if result
    respond({ store: listing.store.details, quote: result })
  end

  def index
    scope = StoreItem.confirmed.where(item_id: food_id(:item_id)).order(:id)
    page = Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
    respond({ listings: page[:records].map(&:details), pagination: page[:pagination] })
  end

  def create
    store = Store.find(food_id(:store_id))
    item = Item.active.find(food_id(:item_id))
    listing = StoreItem.find_or_initialize_by(store: store, external_id: params.expect(:external_id))
    if listing.persisted?
      return conflict unless listing.item_id == item.id

      return respond({ listing: listing.details })
    end

    listing.assign_attributes(params.permit(:original_name, :source_url, *HasPackage::FIELDS))
    listing.item = item
    listing.save!
    respond({ listing: listing.details }, status: :created)
  end

  private

  def conflict
    render_validation_error(external_id: "already linked to another product")
  end
end
