# frozen_string_literal: true

class Api::V1::PublicRecipesController < Api::V1::CatalogController
  allow_unauthenticated_access

  def index
    scope = Recipes::Popular.new.call(params).preload(recipe_items: :item)
    page = Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
    recipes = page[:records].map do |recipe|
      recipe.attributes.slice("id", "name", "description", "favorite_count").merge(recipe.slice("category").compact).merge(Recipes::Photos.for(recipe))
    end
    respond({ recipes: recipes, pagination: page[:pagination] })
  end

  def show
    recipe = Recipe.published.preload(recipe_items: :item).find(params.expect(:id))
    details = Users::Recipes::Serialize.for(recipe: recipe).except(:user_id, :visibility)
    ingredients = recipe.recipe_items.sort_by(&:id).map do |line|
      { item_id: line.item_id, name: line.item.name, image_url: line.item.image_url,
        **line.amount, estimate: line.item.nutrition_estimate }.compact
    end
    basis = Nutrition::Calculate.for(source: recipe)
    nutrition = Nutrition::Calculate.numbers(basis[:totals])
    respond({ recipe: details.merge(ingredients: ingredients, total: nutrition, weight_grams: basis[:weight]&.to_f) })
  end
end
