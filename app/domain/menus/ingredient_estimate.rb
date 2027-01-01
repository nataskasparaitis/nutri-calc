# frozen_string_literal: true

# Only measured, versioned groceries can contribute to a personal menu estimate.
class Menus::IngredientEstimate
  def self.available?(item)
    item&.portion_menu? && !Menus::Combination.available?(item) && item.slice(*Item::PORTION_NUTRIENTS).compact.empty?
  end

  def self.amounts(selections)
    foods = Item.active.groceries_only(true).where(id: selections.pluck(:item_id)).index_by(&:id)
    raise ActionController::ParameterMissing, :menu_components unless foods.size == selections.size

    selections.map do |choice|
      ingredient = foods.fetch(choice.fetch(:item_id))
      raise Nutrition::RecipeBatch::Changed unless choice[:ingredient_version] == ingredient.ingredient_version

      volume = ingredient.volume_label?
      unit = volume ? :millilitres : :grams
      amount = choice[unit]
      basis = volume ? Nutrition::Calculate.volume(ingredient) : Nutrition::Calculate.for(source: ingredient)
      raise ActionController::ParameterMissing, unit unless amount && basis.fetch(:totals).fetch("calories")

      { item_id: ingredient.id, name: ingredient.name, unit => amount.to_f, nutrition: Nutrition::Calculate.portion(basis, amount) }
    end
  end
end
