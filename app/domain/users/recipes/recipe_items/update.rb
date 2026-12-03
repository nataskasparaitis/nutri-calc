# frozen_string_literal: true

class Users::Recipes::RecipeItems::Update
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :recipe_id, :id, :grams

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    recipe_item = user.recipes.active.find(recipe_id).recipe_items.find(id)
    recipe_item.update!(grams: grams)
    recipe_item
  end
end
