# frozen_string_literal: true

class Users::FoodLogEntries::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :entry

  def run
    {
      id: entry.id,
      user_id: entry.user_id,
      grams: entry.grams.to_f,
      eaten_on: entry.eaten_on.iso8601,
      item: entry.item && Items::Serialize.for(item: entry.item),
      recipe: entry.recipe && Users::Recipes::Serialize.for(recipe: entry.recipe)
    }
  end
end
