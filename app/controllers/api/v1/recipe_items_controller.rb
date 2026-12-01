# frozen_string_literal: true

class Api::V1::RecipeItemsController < ApplicationController
  def show
    recipe_item = RecipeItems::Show.for(user: Current.user, id: params.expect(:id))

    render json: {
      code: Api::ResponseCodes::OK,
      recipe_item: RecipeItems::Serialize.for(recipe_item: recipe_item)
    }
  end
end
