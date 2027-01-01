# frozen_string_literal: true

class Users::FoodLogEntries::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :entry

  def run
    values = entry.nutrition
    {
      id: entry.id,
      **entry.nutrition_snapshot.slice("estimated", "measure", "menu_components", "menu_yield").symbolize_keys,
      **(entry.nutrition_snapshot.key?("batch") ? { batch_weight_grams: entry.nutrition_snapshot.fetch("weight")&.to_f } : {}),
      nutrition: values && Nutrition::Calculate.numbers(values),
      user_id: entry.user_id,
      **entry.slice(:millilitres, :grams, :batch_fraction, :portions).compact.symbolize_keys.transform_values(&:to_f),
      meal: entry.meal,
      eaten_on: entry.eaten_on.iso8601,
      item: entry.item && Items::Serialize.for(item: entry.item),
      recipe: entry.recipe && Users::Recipes::Serialize.for(recipe: entry.recipe)
    }
  end
end
