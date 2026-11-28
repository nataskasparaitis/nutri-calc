# frozen_string_literal: true

class Api::V1::ItemsController < ApplicationController
  def create
    item = Items::Create.for(
      creator: Current.user,
      image_url: params.permit(:image_url)[:image_url],
      name: params.expect(:name),
      calories_per_100g: params.expect(:calories_per_100g),
      fat_per_100g: params.expect(:fat_per_100g),
      carbohydrate_per_100g: params.expect(:carbohydrate_per_100g),
      fiber_per_100g: params.expect(:fiber_per_100g),
      protein_per_100g: params.expect(:protein_per_100g),
      salt_per_100g: params.expect(:salt_per_100g)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      item: Items::Serialize.for(item: item)
    },
    status: :created
  end
end
