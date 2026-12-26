# frozen_string_literal: true

class Users::Recipes::Update
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id, :attributes

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    Recipe.transaction do
      recipe = user.recipes.active.lock.find(id)
      recipe.update!(attributes.slice(:name, :category, :visibility, :description, :image_url, :cooked_weight_grams, :serving_grams, :serving_name))
      if recipe.saved_change_to_visibility? && recipe.visibility == "private"
        FavoriteRecipe.where(recipe: recipe).where.not(user_id: user.id).delete_all
      end
      recipe
    end
  end
end
