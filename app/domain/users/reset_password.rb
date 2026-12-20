# frozen_string_literal: true

class Users::ResetPassword
  include Interactor::Initializer

  initialize_with_keyword_params :token, :password

  def run
    User.transaction do
      # Check the password-bound signature while holding the row lock so concurrent replays fail.
      user = User.lock.find_by_token_for(:password_reset, token)
      raise ActionController::ParameterMissing, :token unless user

      user.password = password
      user.save!
      Session.where(user: user).delete_all
    end
  end
end
