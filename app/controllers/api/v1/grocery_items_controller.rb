# frozen_string_literal: true

class Api::V1::GroceryItemsController < Api::V1::GroceryController
  def index
    page = records(list.grocery_items.includes(:item, :alternative_group).order(:id))
    respond({ items: page[:records].map(&:details), pagination: page[:pagination],
              remaining: list.grocery_items.where(purchased: false).count })
  end

  def create
    item = list.grocery_items.create!(name: params.expect(:name))
    respond({ item: item.details }, status: :created)
  end

  def link
    item = list.grocery_items.find(food_id(:id))
    item.with_lock do
      if params.key?(:revision) && params[:revision] != item.revision
        next head :conflict
      end

      item.update!(link_attributes)
    end
    return if performed?

    respond({ item: item.details })
  end

  def update
    item = list.grocery_items.find(food_id(:id))
    value = params[:purchased]
    raise ActionController::ParameterMissing, :purchased unless [ true, false ].include?(value)

    item.update!(purchased: value)
    respond({ item: item.details })
  end
  private

  def link_attributes
    if params[:unlink] == true
      raise ActionController::ParameterMissing, :unlink if params.key?(:item_id) || params.key?(:alternative_group_id)

      return { item: nil, alternative_group: nil, unit: nil, quantity: nil }
    end

    group = params.key?(:alternative_group_id)
    raise ActionController::ParameterMissing, :item_id if group == params.key?(:item_id)

    unit = params.expect(:unit)
    quantity = positive_amount(:quantity)
    raise ActionController::ParameterMissing, :unit unless GroceryItem::UNITS.key?(unit)
    if %w[packs pieces].include?(unit) && quantity.frac.nonzero?
      raise ActionController::ParameterMissing, :quantity
    end

    food = Item.active.find(food_id(:item_id)) unless group
    alternatives = AlternativeGroup.find(food_id(:alternative_group_id)) if group
    { item: food, alternative_group: alternatives, unit: unit, quantity: quantity }
  end
end
