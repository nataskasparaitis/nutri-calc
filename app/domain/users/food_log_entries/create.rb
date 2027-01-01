# frozen_string_literal: true

class Users::FoodLogEntries::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :attributes

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    entry = user.food_log_entries.build
    Users::FoodLogEntries::Assign.for(entry: entry, attributes: attributes)
    user.recipes.active.find(entry.recipe_id) if entry.recipe_id
    Users::FoodLogEntries::AdjustRecipe.call(entry, attributes)
    Menus::Combination.capture(entry, attributes[:menu_components], portions_made: attributes[:menu_yield])
    entry.save!
    entry
  end
end
