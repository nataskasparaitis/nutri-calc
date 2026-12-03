# frozen_string_literal: true

class Users::Recipes::RecipeItems::Destroy
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :recipe_id, :id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    user.recipes.active.find(recipe_id).recipe_items.find(id).destroy!
  end
end
