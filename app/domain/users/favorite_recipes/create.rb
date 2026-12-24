# frozen_string_literal: true

class Users::FavoriteRecipes::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :recipe_id

  def run
    Recipe.transaction do
      recipe = Recipe.visible_to(user).lock.find(recipe_id)
      user.favorite_recipes.create!(recipe: recipe)
    end
  end
end
