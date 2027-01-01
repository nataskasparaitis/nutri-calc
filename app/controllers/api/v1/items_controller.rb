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
    item = Item.active.find(params.expect(:id))
    units = %i[grams millilitres portions].select { |key| params.key?(key) }
    measure = units.first
    raise ActionController::ParameterMissing, :amount unless units.one? && item.portion_menu? == (measure == :portions)
    if measure == :millilitres && !item.volume_label?
      raise ActionController::ParameterMissing, :millilitres
    end

    amount = positive_amount(measure)
    basis = measure == :millilitres ? Nutrition::Calculate.volume(item) : Nutrition::Calculate.for(source: item)
    values = Nutrition::Calculate.portion(basis, amount)

    render json: { code: Api::ResponseCodes::OK, measure => amount.to_f, nutrition: Nutrition::Calculate.numbers(values),
      nutrition_estimate: item.nutrition_estimate }.compact
  end

  def create
    raise Users::Errors::AccessDenied unless Current.user.admin?

    item = Items::Create.for(creator: Current.user, attributes: item_attributes.merge(name: params.expect(:name)))

    render json: {
      code: Api::ResponseCodes::OK,
      item: Items::Serialize.with_favorites(item)
    },
    status: :created
  end

  def update
    item = Items::Update.for(
      user: Current.user,
      id: params.expect(:id),
      attributes: item_attributes
    )

    render json: {
      code: Api::ResponseCodes::OK,
      item: Items::Serialize.with_favorites(item)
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
    item = Item.active.find(params.expect(:id))
    details = Items::Serialize.with_favorites(item)
    if Menus::Combination.available?(item)
      menu = Menus::Combination.new(item)
      details[:menu_choices] = menu.choices
      details[:menu_assortment] = true if menu.assortment?
    end
    render json: { code: Api::ResponseCodes::OK, item: details }
  end

  def index
    result = Items::Index.for(
      search: params.permit(:search)[:search],
      category: params.permit(:category)[:category],
      restaurant: params.permit(:restaurant)[:restaurant],
      groceries_only: params[:groceries_only] == "true",
      page: params.permit(:page)[:page],
      per_page: params.permit(:per_page)[:per_page]
    )

    render json: result.merge(code: Api::ResponseCodes::OK)
  end

  private

  def item_attributes
    params.permit(:image_url, :name, :category, :restaurant).to_h.symbolize_keys.merge(catalog_options).merge(nutrient_attributes)
  end

  def duplicate_item
    render_validation_error(base: "An active item already uses this name or barcode")
  end

  def nutrient_attributes
    params.slice(*Item::LABEL_FIELDS, *Item::PORTION_NUTRIENTS).keys.to_h do |key|
      [ key.to_sym, params[key].nil? ? nil : params.expect(key) ]
    end
  end

  def single_serving
    if params.key?(:serving_millilitres)
      raise ActionController::ParameterMissing, :serving_sizes if params.key?(:serving_grams)

      return serving_attributes(:serving_millilitres).merge(serving_grams: nil)
    end
    fields = serving_attributes
    fields[:serving_millilitres] = nil if fields.key?(:serving_name)
    fields
  end

  def item_servings
    return single_serving unless params.key?(:serving_sizes)

    rows = params[:serving_sizes]
    if !rows.is_a?(Array) || params.key?(:serving_name) || params.key?(:serving_grams) || params.key?(:serving_millilitres)
      raise ActionController::ParameterMissing, :serving_sizes
    end

    unit = nil
    sizes = rows.map do |row|
      unless row.is_a?(ActionController::Parameters) && row[:name].is_a?(String) && row[:name].strip.size.between?(1, 60)
        raise ActionController::ParameterMissing, :serving_sizes
      end

      unit ||= row.key?(:millilitres) ? "millilitres" : "grams"
      raise ActionController::ParameterMissing, :serving_sizes if row.key?(:grams) && row.key?(:millilitres)

      { "name" => row[:name].strip, unit => positive_amount(unit, row).to_f }
    end
    primary = sizes.shift || {}
    { serving_name: primary["name"], serving_grams: primary["grams"],
      serving_millilitres: primary["millilitres"], additional_servings: sizes.presence }
  end

  def catalog_options
    attributes = item_servings.merge(params.permit(*HasPackage::FIELDS).to_h.symbolize_keys)
    if params.key?(:barcode)
      barcode = params[:barcode]
      raise ActionController::ParameterMissing, :barcode unless barcode.nil? || barcode.is_a?(String)

      attributes[:barcode] = barcode
    end
    attributes
  end
end
