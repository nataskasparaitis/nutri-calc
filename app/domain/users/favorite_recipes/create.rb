# frozen_string_literal: true

class Users::FavoriteRecipes::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :recipe_id

  def run
    Recipe.transaction do
      recipe = user.recipes.active.lock.find(recipe_id)
      user.favorite_recipes.create!(recipe: recipe)
    end
  end
end
