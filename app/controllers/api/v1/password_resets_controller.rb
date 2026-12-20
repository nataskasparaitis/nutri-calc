# frozen_string_literal: true

class Api::V1::PasswordResetsController < ApplicationController
  allow_unauthenticated_access

  rate_limit to: 5, within: 15.minutes, with: :render_too_many_requests, only: :create
  rate_limit to: 10, within: 15.minutes, name: "redeem", with: :render_too_many_requests, only: :update

  def create
    PasswordResetJob.perform_later(params.expect(:email).to_s)
    head :accepted
  end

  def update
    Users::ResetPassword.for(token: params.expect(:token).to_s, password: params.expect(:password))
    head :no_content
  end
end
