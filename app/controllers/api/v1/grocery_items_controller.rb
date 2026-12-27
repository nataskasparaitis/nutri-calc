# frozen_string_literal: true

class Api::V1::GroceryItemsController < Api::V1::GroceryController
  def index
    page = records(list.grocery_items.includes(:item, :alternative_group, :checked_by).order(:id))
    summaries = GroceryComment.summaries(page[:records].map(&:id))
    items = page[:records].map { |item| item.details.merge(discussion: summaries[item.id]) }
    respond({ items: items, pagination: page[:pagination], checkout: Shopping::Checkout.new(list, Current.user).summary,
              remaining: list.grocery_items.where(purchased: false).count })
  end

  def create
    item = list.with_shopper_lock(Current.user) { list.grocery_items.create!(name: params.expect(:name)) }
    respond({ item: item.details }, status: :created)
  end

  def link
    change_line(list.grocery_items, link_attributes)
  end

  def update
    if params.key?(:removed)
      removing = boolean(:removed)
      scope = removing ? list.grocery_items : GroceryItem.where(grocery_list: list, grocery_trip_id: nil).where.not(removed_at: nil)
      change_line(scope, { removed_at: removing ? Time.current : nil }, revision_required: true)
    elsif params.key?(:name)
      change_line(list.grocery_items, { name: params.expect(:name) }, revision_required: true)
    else
      change_line(list.grocery_items, { purchased: boolean(:purchased) })
    end
  end

  private

  def boolean(key)
    value = params[key]
    raise ActionController::ParameterMissing, key unless [ true, false ].include?(value)

    value
  end

  def change_line(scope, attributes, revision_required: false)
    list.with_shopper_lock(Current.user) do
      item = scope.lock.find(food_id(:id))
      if (revision_required || params.key?(:revision)) && params[:revision] != item.revision
        next head :conflict
      end

      if attributes.key?(:purchased) && item.purchased != attributes[:purchased]
        attributes[:checked_by] = attributes[:purchased] ? Current.user : nil
      end
      item.update!(attributes)
      respond({ item: item.details })
    end
  end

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
