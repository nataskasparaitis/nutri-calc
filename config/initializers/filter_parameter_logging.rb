# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :nickname, :grams, :weight, :meal, :eaten_on, :nutrition, :servings, :goals, :comment, :passw, :email, :secret, :token, :_key, :crypt, /\Asalt\z/, :certificate, :otp, :ssn, :cvv, :cvc
]
