# frozen_string_literal: true

class Api::V1::PriceWatchesController < Api::V1::CatalogController
  def index
    page = Paginate.for(scope: watches.order(:id), page: params[:page], per_page: params[:per_page])
    respond({ watches: page[:records], pagination: page[:pagination] })
  end

  def create
    targets = %i[item_id favorite_item_id alternative_group_id].count { |key| params.key?(key) }
    raise ActionController::ParameterMissing, :item_id if targets > 1

    watch = watches.new(attributes)
    if params.key?(:favorite_item_id)
      watch.item = Current.user.favorite_items.find(food_id(:favorite_item_id)).item
    elsif params.key?(:item_id)
      watch.item = Item.active.find(food_id(:item_id))
    elsif params.key?(:alternative_group_id)
      watch.alternative_group = AlternativeGroup.find(food_id(:alternative_group_id))
    end
    watch.save!
    respond({ watch: watch }, status: :created)
  end

  def update
    watch = watches.find(food_id(:id))
    watch.update!(attributes)
    respond({ watch: watch })
  end

  def destroy
    watches.find(food_id(:id)).destroy!
    head :no_content
  end

  private

  def watches
    PriceWatch.where(user: Current.user)
  end

  def attributes
    if params.key?(:paused) && ![ true, false ].include?(params[:paused])
      raise ActionController::ParameterMissing, :paused
    end

    result = params.permit(:unit, :area, :target_cents, :cards, :coupons, :paused).to_h
    result[:store] = Store.find(food_id(:store_id)) if params.key?(:store_id)
    result
  end
end
