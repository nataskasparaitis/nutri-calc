# frozen_string_literal: true

class Users::Update
  include Interactor::Initializer

  initialize_with_keyword_params :user, :current_session, :current_password, :id, :attributes

  def run
    raise Users::Errors::AccessDenied unless user.id == id.to_i
    raise Users::Errors::IncorrectCurrentPassword if changes_login? && !user.authenticate(current_password.to_s)
    user.update!(attributes)
    user.sessions.where.not(id: current_session.id).delete_all if attributes.key?(:password)
    user
  end

  private

  def changes_login?
    attributes.key?(:email) || attributes.key?(:password)
  end
end
