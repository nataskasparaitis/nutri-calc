# frozen_string_literal: true

class Users::Recipes::RecipeItems::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :recipe_id, :item_id, :amount

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    Recipe.transaction do
      recipe = user.recipes.active.lock.find(recipe_id)
      line = recipe.recipe_items.build(item_id: item_id)
      Users::Recipes::RecipeItems::SaveAmount.for(line: line, amount: amount)
    end
  end
end
