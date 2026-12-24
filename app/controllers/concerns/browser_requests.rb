# frozen_string_literal: true

module BrowserRequests
  extend ActiveSupport::Concern

  included do
    before_action :protect_browser_request
  end

  private

  def protect_browser_request
    response.set_header("Cache-Control", "private, no-store")
    return if request.get? || request.head?

    origin = request.headers["Origin"]
    site = request.headers["Sec-Fetch-Site"]
    # Non-browser clients such as Bruno send neither browser-controlled header.
    return if origin.nil? && site.nil?
    return if origin == request.base_url && [ nil, "same-origin" ].include?(site) &&
      request.headers["X-Nutri-Client"] == "web"

    access_denied_handler
  end
end
