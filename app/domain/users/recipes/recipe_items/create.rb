# frozen_string_literal: true

class Users::Recipes::RecipeItems::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :recipe_id, :item_id, :grams

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    recipe = user.recipes.active.find(recipe_id)
    item = Item.active.find(item_id)
    recipe.recipe_items.create!(item: item, grams: grams)
  end
end
