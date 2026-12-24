# frozen_string_literal: true

class Users::Recipes::Duplicate
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id, :name

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    Recipe.transaction do
      original = user.recipes.active.lock.find(id)
      copy = original.dup
      copy.update!(name: name, visibility: "private")
      original.recipe_items.includes(:item).each do |ingredient|
        copy.recipe_items.create!(item: ingredient.item, grams: ingredient.grams)
      end
      copy
    end
  end
end
