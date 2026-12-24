# frozen_string_literal: true

class Api::V1::GroceryController < Api::V1::CatalogController
  private

  def list
    @list ||= GroceryList.accessible(Current.user).find(food_id(request.path_parameters.key?(:grocery_list_id) ? :grocery_list_id : :id))
  end

  def owned_list
    raise Users::Errors::AccessDenied unless list.user_id == Current.user.id

    list
  end

  def records(scope)
    Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
  end
end
