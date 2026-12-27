# frozen_string_literal: true

class Users::FoodLogEntries::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :entry

  def run
    values = entry.nutrition
    {
      id: entry.id,
      **entry.nutrition_snapshot.slice("estimated", "measure").symbolize_keys,
      nutrition: values && Nutrition::Calculate.numbers(values),
      user_id: entry.user_id,
      **(entry.millilitres ? { millilitres: entry.millilitres.to_f } : { grams: entry.grams.to_f }),
      meal: entry.meal,
      eaten_on: entry.eaten_on.iso8601,
      item: entry.item && Items::Serialize.for(item: entry.item),
      recipe: entry.recipe && Users::Recipes::Serialize.for(recipe: entry.recipe)
    }
  end
end
