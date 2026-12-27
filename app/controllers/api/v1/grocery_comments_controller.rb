# frozen_string_literal: true

class Api::V1::GroceryCommentsController < Api::V1::GroceryController
  def index
    page = records(comments.includes(:user).order(:created_at, :id))
    respond({ comments: page[:records].map(&:details), pagination: page[:pagination] })
  end

  def create
    comment = list.with_shopper_lock(Current.user) { comments.create!(user: Current.user, body: params.expect(:body)) }
    respond({ comment: comment.details }, status: :created)
  end

  private

  def comments
    list.grocery_items.find(food_id(:grocery_item_id)).grocery_comments
  end
end
