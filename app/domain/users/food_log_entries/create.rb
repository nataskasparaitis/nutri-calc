# frozen_string_literal: true

class Users::FoodLogEntries::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :attributes

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    entry = user.food_log_entries.build(attributes.slice(:item_id, :recipe_id, :grams, :eaten_on))
    user.recipes.active.find(entry.recipe_id) if entry.recipe_id
    entry.save!
    entry
  end
end
