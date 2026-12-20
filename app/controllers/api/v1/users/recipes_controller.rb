# frozen_string_literal: true

class Api::V1::Users::RecipesController < ApplicationController
  def show
    recipe = Users::Recipes::Show.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      id: params.expect(:id)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      recipe: Users::Recipes::Serialize.for(recipe: recipe)
    }
  end

  def create
    recipe = Users::Recipes::Create.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      name: params.expect(:name)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      recipe: Users::Recipes::Serialize.for(recipe: recipe)
    },
    status: :created
  end

  def update
    recipe = Users::Recipes::Update.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      id: params.expect(:id),
      name: params.expect(:name)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      recipe: Users::Recipes::Serialize.for(recipe: recipe)
    }
  end

  def destroy
    Users::Recipes::SoftDelete.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      id: params.expect(:id)
    )

    head :no_content
  end
end
