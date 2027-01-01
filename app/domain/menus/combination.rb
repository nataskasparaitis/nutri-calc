# frozen_string_literal: true

class Menus::Combination
  def self.available?(item)
    item&.nutrition_source&.fetch("configurable", false)
  end

  def initialize(item)
    @item = item
  end

  def assortment?
    @item.nutrition_source["assortment"] == true
  end

  def choices
    candidates.order(:name).map do |part|
      Items::Serialize.for(item: part).slice(:id, :name, :restaurant, :menu_basis, :package_weight_grams, *Item::NUTRIENTS, *Item::PORTION_NUTRIENTS)
    end
  end

  def self.capture(entry, selections, portions_made: nil)
    return unless selections || available?(entry.item)

    valid = portions_made ? Menus::IngredientEstimate.available?(entry.item) : available?(entry.item)
    raise ActionController::ParameterMissing, :menu_components unless valid && selections && entry.portions && !entry.recipe_id

    amounts = portions_made ? Menus::IngredientEstimate.amounts(selections) : new(entry.item).amounts(selections)
    totals = Nutrition::Calculate::NUTRIENTS.index_with do |key|
      values = amounts.map { |row| row.fetch(:nutrition).fetch(key) }
      values.sum unless values.include?(nil)
    end
    entry.store_nutrition({ weight: portions_made || 1, totals: totals })
    entry.nutrition_snapshot["menu_components"] = amounts.as_json
    entry.nutrition_snapshot["estimated"] = true
    entry.nutrition_snapshot["menu_yield"] = portions_made.to_f if portions_made
  end

  def amounts(selections)
    parts = candidates.where(id: selections.pluck(:item_id)).index_by(&:id)
    raise ActionController::ParameterMissing, :menu_components unless parts.size == selections.size

    selections.map do |choice|
      part = parts.fetch(choice.fetch(:item_id))
      basis = Nutrition::Calculate.for(source: part)
      measured = choice[:grams] && assortment? && part.portion_menu? && part.package_weight_grams
      basis[:weight] = part.package_weight_grams if measured
      unit = part.weighed_menu? || measured ? :grams : :portions
      amount = choice[unit]
      raise ActionController::ParameterMissing, unit unless amount

      values = Nutrition::Calculate.portion(basis, amount)
      { item_id: part.id, name: part.name, unit => amount.to_f, nutrition: values }
    end
  end

  private

  def candidates
    menu = Item.active.where(restaurant: @item.restaurant).where.not(id: @item.id)
    menu.where.not(calories_per_portion: nil).or(menu.where.not(calories_per_100g: nil))
  end
end
