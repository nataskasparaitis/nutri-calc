# frozen_string_literal: true

class Users::Recipes::Show
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    user.recipes.active.preload(recipe_items: :item).find(id)
  end
end
