# frozen_string_literal: true

class Api::V1::Users::ItemsController < Api::V1::Users::PrivateController
  def recent
    render_items(frequent: false)
  end

  def frequent
    render_items(frequent: true)
  end

  private

  def render_items(frequent:)
    result = Users::Items::Ranked.for(
      user: Current.user,
      frequent: frequent,
      search: params.permit(:search)[:search],
      category: params.permit(:category)[:category],
      restaurant: params.permit(:restaurant)[:restaurant],
      groceries_only: params[:groceries_only] == "true",
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page]
    )
    render json: result.merge(code: Api::ResponseCodes::OK)
  end
end
