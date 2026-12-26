# frozen_string_literal: true

class Api::V1::Users::FavoriteRecipesController < Api::V1::Users::PrivateController
  def membership
    return memberships if params.key?(:recipe_ids)

    recipe = Recipe.visible_to(Current.user).find(food_id(:recipe_id))
    id = Current.user.favorite_recipes.where(recipe: recipe).pick(:id)
    render json: { code: Api::ResponseCodes::OK, favorite_id: id }
  end

  def create
    favorite = Users::FavoriteRecipes::Create.for(user: Current.user, recipe_id: food_id(:recipe_id))
    render json: { code: Api::ResponseCodes::OK, favorite_recipe: serialize(favorite) }, status: :created
  end

  def index
    visible = Recipe.visible_to(Current.user)
    collection = visible.where(id: Current.user.favorite_recipes.select(:recipe_id))
    recipes = Recipes::Search.apply(collection.in_category(params.permit(:category)[:category]), params.permit(:search)[:search])
    scope = Current.user.favorite_recipes.eager_load(:recipe).merge(recipes).preload(recipe: { recipe_items: :item }).order(id: :desc)
    page = Paginate.for(scope: scope, page: params.permit(:page)[:page], per_page: params.permit(:per_page)[:per_page])
    render json: {
      available_categories: collection.available_categories,
      code: Api::ResponseCodes::OK, favorite_recipes: page[:records].map { |favorite| serialize(favorite) },
      pagination: page[:pagination]
    }
  end

  def destroy
    Current.user.favorite_recipes.find(params.expect(:id)).destroy!
    head :no_content
  end

  private

  def memberships
    matches = Current.user.favorite_recipes.joins(:recipe).merge(Recipe.visible_to(Current.user)).where(recipe_id: food_ids(:recipe_ids))
    render json: { code: Api::ResponseCodes::OK, memberships: matches.pluck(:recipe_id, :id).to_h }
  end

  def serialize(favorite)
    { id: favorite.id, recipe: Users::Recipes::Serialize.for(recipe: favorite.recipe) }
  end
end
