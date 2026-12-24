# frozen_string_literal: true

class Api::V1::PricesController < Api::V1::CatalogController
  before_action :require_admin, only: :create

  def index
    page = Paginate.for(scope: listing.item_prices.order(checked_at: :desc), page: params[:page], per_page: params[:per_page])
    now = Time.current
    respond({ prices: page[:records].map { |price| price.details(now) }, pagination: page[:pagination] })
  end

  def create
    if params.key?(:available) && ![ true, false ].include?(params[:available])
      raise ActionController::ParameterMissing, :available
    end

    attributes = params.permit(*ItemPrice::FIELDS).to_h
    %w[valid_from valid_until].each do |key|
      attributes[key] = Time.iso8601(params.expect(key.to_sym)) if attributes.key?(key)
    end
    price = listing.item_prices.create!(attributes.merge(checked_at: Time.current))
    respond({ price: price.details(Time.current) }, status: :created)
  rescue ArgumentError, TypeError
    render_validation_error(base: "Use ISO 8601 timestamps with a time zone")
  end

  private

  def listing
    StoreItem.confirmed.find(food_id(:store_item_id))
  end
end
