# frozen_string_literal: true

class Users::Recipes::RecipeItems::Index
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :recipe_id, :page, :per_page, :item_id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    recipe = user.recipes.active.find(recipe_id)

    lines = recipe.recipe_items.includes(:item).order(:id)
    lines = lines.where(item_id: item_id) if item_id

    result = Paginate.for(
      scope: lines,
      page: page,
      per_page: per_page
    )

    {
      recipe_items: result[:records].map { |recipe_item| Users::Recipes::RecipeItems::Serialize.for(recipe_item: recipe_item) },
      pagination: result[:pagination]
    }
  end
end
