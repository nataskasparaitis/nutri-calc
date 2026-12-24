# frozen_string_literal: true

class Api::V1::GroceryListsController < Api::V1::GroceryController
  def index
    page = records(GroceryList.accessible(Current.user).order(:id))
    respond({ lists: page[:records], pagination: page[:pagination] })
  end

  def create
    record = GroceryList.create!(user: Current.user, name: params.expect(:name))
    respond({ list: record }, status: :created)
  end

  def show
    respond({ list: list })
  end

  def update
    owned_list.update!(name: params.expect(:name))
    respond({ list: list })
  end

  def destroy
    owned_list.destroy!
    head :no_content
  end
end
