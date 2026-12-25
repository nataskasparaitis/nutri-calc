# frozen_string_literal: true

require "action_dispatch/middleware/static"

module NutriCalc
  class ClientSite
    ROUTE = %r{\A/(?:|(?:account|add|entries|foods|groceries|imports|price-checks|prices|progress|public/recipes|recipes)(?:/[a-zA-Z0-9_-]+)*/?)\z}
    ASSET = %r{\A/assets/[a-zA-Z0-9_.-]+-[a-zA-Z0-9_-]{8,}\.(?:js|css|woff2?|svg|png)\z}
    SECURITY = {
      "content-security-policy" => "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'; " \
        "style-src 'self' 'unsafe-inline'; img-src 'self' https:; object-src 'none'",
      "permissions-policy" => "camera=(self), microphone=(), geolocation=()",
      "referrer-policy" => "no-referrer",
      "x-content-type-options" => "nosniff"
    }.freeze

    def initialize(app, root)
      @app = app
      @html = ActionDispatch::FileHandler.new(root, headers: SECURITY.merge("cache-control" => "no-cache"))
      @assets = ActionDispatch::FileHandler.new(root, headers: SECURITY.merge("cache-control" => "public, max-age=31536000, immutable"))
    end

    def call(env)
      request = Rack::Request.new(env)
      return @app.call(env) unless request.get? || request.head?

      path = request.path_info
      return @assets.call(env) if ASSET.match?(path)
      return @app.call(env) unless ROUTE.match?(path) && env["HTTP_ACCEPT"].to_s.include?("text/html")

      @html.call(env.merge("PATH_INFO" => "/index.html"))
    end
  end
end
