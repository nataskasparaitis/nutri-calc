# frozen_string_literal: true

class Api::V1::GroceryTripsController < Api::V1::GroceryController
  def index
    page = records(list.grocery_trips.includes(:buyer).order(id: :desc))
    respond({ trips: page[:records].map(&:summary), pagination: page[:pagination] })
  end

  def show
    trip = list.grocery_trips.find(food_id(:id))
    page = records(trip.lines)
    respond({ items: page[:records], pagination: page[:pagination] })
  end

  def create
    trip = Shopping::Checkout.new(list, Current.user).complete!(params.expect(:revision))
    respond({ trip: trip.summary }, status: :created)
  rescue Shopping::Checkout::Changed
    head :conflict
  end
end
