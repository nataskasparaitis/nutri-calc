# frozen_string_literal: true

class Api::V1::Users::PrivateController < ApplicationController
  include FoodParameters

  before_action :require_owner

  private

  def require_owner
    raise Users::Errors::AccessDenied unless Current.user.id == params.expect(:user_id).to_i
  end
end
