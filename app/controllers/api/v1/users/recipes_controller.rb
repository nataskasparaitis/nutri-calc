# frozen_string_literal: true

class Api::V1::Users::RecipesController < ApplicationController
  include FoodParameters

  def duplicate
    copy = Users::Recipes::Duplicate.for(
      user: Current.user, user_id: params.expect(:user_id), id: params.expect(:id), name: params.expect(:name)
    )
    render json: { code: Api::ResponseCodes::OK, recipe: Users::Recipes::Serialize.for(recipe: copy) }, status: :created
  end

  def nutrition
    recipe = Users::Recipes::Show.for(user: Current.user, user_id: params.expect(:user_id), id: params.expect(:id))
    batch = Nutrition::RecipeBatch.capture(recipe)
    basis = batch.basis
    per_100g = Nutrition::Calculate.portion(basis, 100)

    render json: {
      code: Api::ResponseCodes::OK,
      weight_grams: basis[:weight]&.to_f,
      batch: batch.details,
      total: Nutrition::Calculate.numbers(basis[:totals]),
      per_100g: per_100g && Nutrition::Calculate.numbers(per_100g)
    }
  end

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

  def index
    result = Users::Recipes::Index.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      category: params.permit(:category)[:category],
      search: params.permit(:search)[:search],
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page]
    )

    render json: {
      code: Api::ResponseCodes::OK,
      available_categories: result[:available_categories],
      recipes: result[:recipes],
      pagination: result[:pagination]
    }
  end

  def create
    recipe = Users::Recipes::Create.for(
      user: Current.user,
      user_id: params.expect(:user_id),
      attributes: recipe_attributes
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
      attributes: recipe_attributes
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

  private

  def recipe_attributes
    attributes = serving_attributes
    if params.key?(:category)
      raise ActionController::ParameterMissing, :category unless params[:category].nil? || params[:category].is_a?(String)

      attributes[:category] = params[:category]
    end
    if params.key?(:image_url)
      raise ActionController::ParameterMissing, :image_url unless params[:image_url].nil? || params[:image_url].is_a?(String)

      attributes[:image_url] = params[:image_url]
    end
    attributes[:visibility] = params.expect(:visibility) if params.key?(:visibility)
    attributes[:description] = params[:description] if params.key?(:description) && (params[:description].nil? || params[:description].is_a?(String))
    if params.key?(:cooked_weight_grams)
      attributes[:cooked_weight_grams] = params[:cooked_weight_grams].nil? ? nil : positive_amount(:cooked_weight_grams)
    end
    attributes[:name] = params.expect(:name) if action_name == "create" || params.key?(:name) || attributes.empty?
    attributes
  end
end
