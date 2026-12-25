# frozen_string_literal: true

class Api::V1::GroceryListsController < Api::V1::GroceryController
  def basket
    stores = Store.where(enabled: true).order(:id)
    stores = stores.where(area: params.expect(:area)) if params.key?(:area)
    if params.key?(:store_ids)
      ids = params.expect(:store_ids).to_s.split(",", -1).uniq
      unless ids.size.between?(1, 12) && ids.all? { |id| id.match?(/\A[1-9]\d{0,17}\z/) }
        raise ActionController::ParameterMissing, :store_ids
      end
      stores = stores.where(id: ids)
    end
    respond(Shopping::Basket.new(list.grocery_items.where(purchased: false), stores, quote_options).call(split: params[:split] == "true"))
  rescue Shopping::Allocation::TooLarge
    render_validation_error(base: "Select fewer stores or reduce the basket quantities")
  end

  def index
    page = records(GroceryList.accessible(Current.user).order(:id))
    respond({ lists: page[:records], pagination: page[:pagination] })
  end

  def create
    record = GroceryList.create!(user: Current.user, name: params.expect(:name))
    respond({ list: record }, status: :created)
  end

  def show
    respond({ list: list, revision: list.updated_at.utc.iso8601(6) })
  end

  def update
    owned_list.update!(name: params.expect(:name))
    respond({ list: list })
  end

  def destroy
    owned_list.destroy!
    head :no_content
  end
end
