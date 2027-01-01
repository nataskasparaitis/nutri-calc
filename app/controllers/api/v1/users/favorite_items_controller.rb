# frozen_string_literal: true

class Api::V1::Users::FavoriteItemsController < Api::V1::Users::PrivateController
  # Return only the current page's matches, even for large collections.
  def membership
    matches = Current.user.favorite_items.joins(:item).merge(Item.active).where(item_id: food_ids(:item_ids))
    render json: { code: Api::ResponseCodes::OK, memberships: matches.pluck(:item_id, :id).to_h }
  end

  def index
    result = Users::FavoriteItems::Index.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      search: params.permit(:search)[:search],
      category: params.permit(:category)[:category],
      restaurant: params.permit(:restaurant)[:restaurant],
      groceries_only: params[:groceries_only] == "true",
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page]
    )

    render json: result.merge(code: Api::ResponseCodes::OK)
  end

  def create
    favorite_item = Users::FavoriteItems::Create.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      item_id: food_id(:item_id)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      favorite_item: Users::FavoriteItems::Serialize.for(favorite_item: favorite_item)
    }, status: :created
  end

  def show
    favorite_item = Users::FavoriteItems::Show.for(user: Current.user, user_id: params.expect(:user_id), id: params.expect(:id))

    render json: {
      code: Api::ResponseCodes::OK,
      favorite_item: Users::FavoriteItems::Serialize.for(favorite_item: favorite_item)
    }
  end

  def destroy
    Users::FavoriteItems::Destroy.for(user: Current.user, user_id: params.expect(:user_id), id: params.expect(:id))
    head :no_content
  end
end
