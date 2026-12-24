# frozen_string_literal: true

class Api::V1::ItemsController < ApplicationController
  include FoodParameters

  allow_unauthenticated_access only: %i[show index nutrition]

  rate_limit to: 30, within: 1.minute, only: :barcode_lookup, with: :render_too_many_requests
  rescue_from ActiveRecord::RecordNotUnique, with: :duplicate_item

  def barcode_lookup
    barcode = params.expect(:barcode)
    raise ActionController::ParameterMissing, :barcode unless Items::Barcode.valid?(barcode)

    result = Items::BarcodeLookup.for(barcode: barcode, external: params[:external] == "true")
    render json: result.merge(code: Api::ResponseCodes::OK)
  end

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
      options: catalog_options,
      image_url: params.permit(:image_url)[:image_url],
      name: params.expect(:name),
      **Item::NUTRIENTS.index_with(nil).merge(nutrient_attributes)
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
      attributes: params.permit(:image_url, :name).to_h.merge(catalog_options).merge(nutrient_attributes)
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

  private

  def duplicate_item
    render_validation_error(base: "An active item already uses this name or barcode")
  end

  def nutrient_attributes
    params.slice(*Item::NUTRIENTS).keys.to_h do |key|
      [ key.to_sym, params[key].nil? ? nil : params.expect(key) ]
    end
  end

  def catalog_options
    attributes = serving_attributes.merge(params.permit(*HasPackage::FIELDS).to_h.symbolize_keys)
    if params.key?(:barcode)
      barcode = params[:barcode]
      raise ActionController::ParameterMissing, :barcode unless barcode.nil? || barcode.is_a?(String)

      attributes[:barcode] = barcode
    end
    attributes
  end
end
