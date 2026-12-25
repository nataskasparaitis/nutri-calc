# frozen_string_literal: true

class Api::V1::Users::FavoriteItemsController < Api::V1::Users::PrivateController
  # Return only the current page's matches, even for large collections.
  def membership
    ids = params.expect(:item_ids).to_s
    raise ActionController::ParameterMissing, :item_ids unless ids.match?(/\A[1-9]\d{0,18}(?:,[1-9]\d{0,18}){0,99}\z/)

    matches = Current.user.favorite_items.joins(:item).merge(Item.active).where(item_id: ids.split(","))
    render json: { code: Api::ResponseCodes::OK, memberships: matches.pluck(:item_id, :id).to_h }
  end

  def index
    result = Users::FavoriteItems::Index.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page]
    )

    render json: {
      code: Api::ResponseCodes::OK,
      favorite_items: result[:favorite_items],
      pagination: result[:pagination]
    }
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
