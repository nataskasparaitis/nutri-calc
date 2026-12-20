# frozen_string_literal: true

class Api::V1::Users::FavoriteItemsController < ApplicationController
  include FoodParameters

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
