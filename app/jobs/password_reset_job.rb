# frozen_string_literal: true

class PasswordResetJob < ApplicationJob
  self.log_arguments = false

  def perform(email)
    user = User.find_by(email: email)
    PasswordMailer.reset(user).deliver_now if user
  end
end
