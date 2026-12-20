# frozen_string_literal: true

class Api::V1::Users::FavoriteRecipesController < Api::V1::Users::PrivateController
  def create
    favorite = Users::FavoriteRecipes::Create.for(user: Current.user, recipe_id: food_id(:recipe_id))
    render json: { code: Api::ResponseCodes::OK, favorite_recipe: serialize(favorite) }, status: :created
  end

  def index
    scope = Current.user.favorite_recipes.eager_load(:recipe).merge(Recipe.active).order(id: :desc)
    page = Paginate.for(scope: scope, page: params.permit(:page)[:page], per_page: params.permit(:per_page)[:per_page])
    render json: {
      code: Api::ResponseCodes::OK, favorite_recipes: page[:records].map { |favorite| serialize(favorite) },
      pagination: page[:pagination]
    }
  end

  def destroy
    Current.user.favorite_recipes.find(params.expect(:id)).destroy!
    head :no_content
  end

  private

  def serialize(favorite)
    { id: favorite.id, recipe: Users::Recipes::Serialize.for(recipe: favorite.recipe) }
  end
end
