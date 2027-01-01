# frozen_string_literal: true

class Menus::Combination
  def self.available?(item)
    item&.nutrition_source&.fetch("configurable", false)
  end

  def initialize(item)
    @item = item
  end

  def choices
    candidates.order(:name).map do |part|
      Items::Serialize.for(item: part).slice(:id, :name, :restaurant, :menu_basis, *Item::NUTRIENTS, *Item::PORTION_NUTRIENTS)
    end
  end

  def self.capture(entry, selections)
    return unless selections || available?(entry.item)

    raise ActionController::ParameterMissing, :menu_components unless selections && entry.portions && available?(entry.item) && !entry.recipe_id

    new(entry.item).capture(entry, selections)
  end

  def capture(entry, selections)
    parts = candidates.where(id: selections.pluck(:item_id)).index_by(&:id)
    raise ActionController::ParameterMissing, :menu_components unless parts.size == selections.size

    amounts = selections.map do |choice|
      part = parts.fetch(choice.fetch(:item_id))
      unit = part.weighed_menu? ? :grams : :portions
      amount = choice[unit]
      raise ActionController::ParameterMissing, unit unless amount

      values = Nutrition::Calculate.portion(Nutrition::Calculate.for(source: part), amount)
      { item_id: part.id, name: part.name, unit => amount.to_f, nutrition: values }
    end
    totals = Nutrition::Calculate::NUTRIENTS.index_with do |key|
      values = amounts.map { |row| row.fetch(:nutrition).fetch(key) }
      values.sum unless values.include?(nil)
    end
    entry.store_nutrition({ weight: 1, totals: totals })
    entry.nutrition_snapshot["menu_components"] = amounts.as_json
    entry.nutrition_snapshot["estimated"] = true
  end

  private

  def candidates
    menu = Item.active.where(restaurant: @item.restaurant).where.not(id: @item.id)
    menu.where.not(calories_per_portion: nil).or(menu.where.not(calories_per_100g: nil))
  end
end
