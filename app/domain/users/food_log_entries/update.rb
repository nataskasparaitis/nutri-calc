# frozen_string_literal: true

class Users::FoodLogEntries::Update
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id, :attributes

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    FoodLogEntry.transaction do
      entry = user.food_log_entries.lock.find(id)
      entry.assign_attributes(attributes.slice(:item_id, :recipe_id, :grams, :eaten_on))
      user.recipes.active.find(entry.recipe_id) if entry.will_save_change_to_recipe_id? && entry.recipe_id
      entry.save!
      entry
    end
  end
end
