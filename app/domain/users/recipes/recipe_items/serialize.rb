# frozen_string_literal: true

class Users::Recipes::RecipeItems::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :recipe_item

  def run
    {
      id: recipe_item.id,
      recipe_id: recipe_item.recipe_id,
      grams: recipe_item.grams.to_f,
      item: Items::Serialize.for(item: recipe_item.item)
    }
  end
end
