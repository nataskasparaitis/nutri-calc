# frozen_string_literal: true

class PasswordMailer < ApplicationMailer
  def reset(user)
    mail(
      to: user.email,
      from: ENV.fetch("MAIL_FROM", "nutri-calc@example.com"),
      subject: "Reset your Nutri Calc password",
      content_type: "text/plain",
      body: "Your reset token expires in 15 minutes.\n\n#{user.password_reset_token}\n\n" \
            "If you did not request a reset, ignore this email."
    )
  end
end
