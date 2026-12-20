# frozen_string_literal: true

class Users::Recipes::SoftDelete
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    recipe = user.recipes.active.find(id)
    recipe.with_lock do
      recipe.update!(deleted_at: Time.current)
      user.favorite_recipes.where(recipe: recipe).delete_all
    end
    recipe
  end
end
