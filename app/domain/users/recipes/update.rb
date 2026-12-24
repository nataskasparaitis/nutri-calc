# frozen_string_literal: true

class Users::Recipes::Update
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id, :attributes

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i
    recipe = user.recipes.active.find(id)
    recipe.update!(attributes.slice(:name, :visibility, :description, :cooked_weight_grams, :serving_grams, :serving_name))
    recipe
  end
end
