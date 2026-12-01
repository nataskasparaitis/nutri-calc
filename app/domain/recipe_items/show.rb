# frozen_string_literal: true

class RecipeItems::Show
  include Interactor::Initializer

  initialize_with_keyword_params :user, :id

  def run
    RecipeItem.where(recipe: user.recipes.active).find(id)
  end
end
