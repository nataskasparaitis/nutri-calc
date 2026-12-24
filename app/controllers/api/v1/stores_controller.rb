# frozen_string_literal: true

class Api::V1::StoresController < ApplicationController
  def index
    stores = Store.order(:source, :area)
    render json: { code: Api::ResponseCodes::OK, stores: stores.map(&:details) }
  end
end
