# frozen_string_literal: true

class Api::V1::Users::Recipes::RecipeItemsController < ApplicationController
  include FoodParameters

  def index
    result = Users::Recipes::RecipeItems::Index.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      recipe_id: params.expect(:recipe_id),
      item_id: params.key?(:item_id) ? food_id(:item_id) : nil,
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page]
    )

    render json: {
      code: Api::ResponseCodes::OK,
      recipe_items: result[:recipe_items],
      pagination: result[:pagination]
    }
  end

  def show
    recipe_item = Users::Recipes::RecipeItems::Show.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      recipe_id: params.expect(:recipe_id),
      id: params.expect(:id)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      recipe_item: Users::Recipes::RecipeItems::Serialize.for(recipe_item: recipe_item)
    }
  end

  def create
    recipe_item = Users::Recipes::RecipeItems::Create.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      recipe_id: params.expect(:recipe_id),
      item_id: food_id(:item_id),
      amount: ingredient_amount
    )

    render json: {
      code: Api::ResponseCodes::OK,
      recipe_item: Users::Recipes::RecipeItems::Serialize.for(recipe_item: recipe_item)
    },
    status: :created
  end

  def update
    recipe_item = Users::Recipes::RecipeItems::Update.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      recipe_id: params.expect(:recipe_id),
      id: params.expect(:id),
      amount: ingredient_amount
    )

    render json: {
      code: Api::ResponseCodes::OK,
      recipe_item: Users::Recipes::RecipeItems::Serialize.for(recipe_item: recipe_item)
    }
  end

  def destroy
    Users::Recipes::RecipeItems::Destroy.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      recipe_id: params.expect(:recipe_id),
      id: params.expect(:id)
    )

    head :no_content
  end

  private

  def ingredient_amount
    if params.key?(:servings) || params.key?(:serving_name) || params.key?(:serving_grams) || params.key?(:serving_millilitres)
      raise ActionController::ParameterMissing, :servings if params.key?(:grams) || params.key?(:millilitres)
      raise ActionController::ParameterMissing, :servings if params.key?(:serving_grams) && params.key?(:serving_millilitres)

      key = params.key?(:serving_millilitres) ? :serving_millilitres : :serving_grams
      return {
        servings: positive_amount(:servings),
        serving_name: params.expect(:serving_name),
        key => positive_amount(key)
      }
    end

    if params.key?(:millilitres)
      raise ActionController::ParameterMissing, :millilitres if params.key?(:grams)

      { millilitres: positive_amount(:millilitres), grams: nil }
    else
      { grams: params.expect(:grams), millilitres: nil }
    end
  end
end
