# frozen_string_literal: true

class Users::Recipes::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :recipe

  def run
    {
      id: recipe.id,
      user_id: recipe.user_id,
      name: recipe.name,
      category: recipe.category,
      visibility: recipe.visibility,
      description: recipe.description,
      cooked_weight_grams: recipe.cooked_weight_grams&.to_f
    }.compact.merge(recipe.serving_attributes).merge(Recipes::Photos.for(recipe))
  end
end
