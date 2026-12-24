# frozen_string_literal: true

class Api::V1::CatalogController < ApplicationController
  include FoodParameters

  private

  def quote_options
    packs = params.fetch(:packs, 1).to_s
    raise ActionController::ParameterMissing, :packs unless packs.match?(/\A[1-9]\d{0,3}\z/)

    { packs: packs.to_i, cards: params[:cards].to_s.split(","), coupons: params[:coupons].to_s.split(","), at: Time.current }
  end

  def require_admin
    raise Users::Errors::AccessDenied unless Current.user.admin?
  end

  def respond(data, status: :ok)
    render json: data.merge(code: Api::ResponseCodes::OK), status: status
  end
end
