# Run inside the isolated production image only. No account data or infrastructure required.
require "open3"
require "securerandom"

abort "Expected a production image" unless ENV["RAILS_ENV"] == "production"

ENV["APP_HOST"] = "release.example.test"
ENV["SECRET_KEY_BASE"] = SecureRandom.hex(64)
require_relative "../config/environment"

%w[png jpeg webp].each do |format|
  sample, _, status = Open3.capture3(Catalog::PhotoDecoder.command, "-size", "40x40", "gradient:red-blue", "#{format}:-", binmode: true)
  abort "Photo decoder unavailable for #{format}" unless status.success? && Catalog::PhotoDecoder.call(sample)
end

request = Rack::MockRequest.new(->(env) do
  env["HTTP_HOST"] = env.fetch("SERVER_NAME")
  Rails.application.call(env)
end)
origin = "https://release.example.test"
browser = { "HTTP_ACCEPT" => "text/html" }
abort "Health check failed" unless request.get("http://release.example.test/up").ok?
abort "HTTPS redirect missing" unless request.get("http://release.example.test/foods", browser).redirect?
abort "Unexpected host accepted" unless request.get("https://other.example.test/foods", browser).status == 403

page = request.get("#{origin}/foods/1", browser)
abort "Expected the website" unless page.ok? && page["cache-control"].include?("no-cache")
abort "Missing HSTS" unless page["strict-transport-security"]
abort "Missing frame protection" unless page["content-security-policy"].include?("frame-ancestors 'none'")
script = page.body[%r{src="(/assets/[^"]+\.js)"}, 1]
abort "Missing script" unless script

bundle = request.get(origin + script, "HTTP_ACCEPT_ENCODING" => "gzip")
abort "Missing compressed asset" unless bundle.ok? && bundle["content-encoding"] == "gzip"
abort "Incorrect asset caching" unless bundle["cache-control"].include?("immutable")
abort "Missing asset served HTML" unless request.get("#{origin}/assets/missing0-nothing0.js", browser).status == 404

missing = request.get("#{origin}/api/v1/missing", "HTTP_ACCEPT" => "application/json")
abort "Incorrect API fallback" unless missing.status == 404 && missing.media_type == "application/json"
puts "Production image smoke test passed"
