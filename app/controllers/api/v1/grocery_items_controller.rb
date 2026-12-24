# frozen_string_literal: true

class Api::V1::GroceryItemsController < Api::V1::GroceryController
  def index
    page = records(list.grocery_items.order(:id))
    respond({ items: page[:records], pagination: page[:pagination] })
  end

  def create
    item = list.grocery_items.create!(name: params.expect(:name))
    respond({ item: item }, status: :created)
  end

  def update
    item = list.grocery_items.find(food_id(:id))
    value = params[:purchased]
    raise ActionController::ParameterMissing, :purchased unless [ true, false ].include?(value)

    item.update!(purchased: value)
    respond({ item: item })
  end
end
