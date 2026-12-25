# frozen_string_literal: true

class Users::Recipes::Duplicate
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id, :name

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    Recipe.transaction do
      original = Recipe.visible_to(user).lock.find(id)
      raise ActiveRecord::RecordNotFound if original.user_id != user.id && original.recipe_items.empty?

      copy = original.dup
      copy.update!(user: user, name: name, visibility: "private")
      original.recipe_items.includes(:item).each do |ingredient|
        copy.recipe_items.create!(item: ingredient.item, grams: ingredient.grams)
      end
      copy
    end
  end
end
