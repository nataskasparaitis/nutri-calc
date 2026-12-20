# frozen_string_literal: true

class Api::V1::ItemsController < ApplicationController
  include FoodParameters

  allow_unauthenticated_access only: %i[show index nutrition]

  def nutrition
    item = Items::Show.for(id: params.expect(:id))
    grams = positive_amount(:grams)
    basis = Nutrition::Calculate.for(source: item)
    values = Nutrition::Calculate.portion(basis, grams)

    render json: { code: Api::ResponseCodes::OK, grams: grams.to_f, nutrition: Nutrition::Calculate.numbers(values) }
  end

  def create
    raise Users::Errors::AccessDenied unless Current.user.admin?

    item = Items::Create.for(
      creator: Current.user,
      options: serving_attributes,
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

  def update
    item = Items::Update.for(
      user: Current.user,
      id: params.expect(:id),
      attributes: params.permit(
        :image_url,
        :name,
        :calories_per_100g,
        :fat_per_100g,
        :carbohydrate_per_100g,
        :fiber_per_100g,
        :protein_per_100g,
        :salt_per_100g
      ).to_h.merge(serving_attributes)
    )

    render json: {
      code: Api::ResponseCodes::OK,
      item: Items::Serialize.for(item: item)
    }
  end

  def destroy
    Items::SoftDelete.for(
      user: Current.user,
      id: params.expect(:id)
    )

    head :no_content
  end

  def show
    item = Items::Show.for(id: params.expect(:id))

    render json: {
      code: Api::ResponseCodes::OK,
      item: Items::Serialize.for(item: item)
    }
  end

  def index
    result = Items::Index.for(
      search: params.permit(:search)[:search],
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page]
    )

    render json: {
      code: Api::ResponseCodes::OK,
      items: result[:items],
      pagination: result[:pagination]
    }
  end
end
