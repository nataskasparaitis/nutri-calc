# frozen_string_literal: true

class Api::V1::CatalogController < ApplicationController
  include FoodParameters

  private

  def require_admin
    raise Users::Errors::AccessDenied unless Current.user.admin?
  end

  def respond(data, status: :ok)
    render json: data.merge(code: Api::ResponseCodes::OK), status: status
  end
end
