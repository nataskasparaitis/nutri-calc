require "rails_helper"
require "tmpdir"
require "zlib"

RSpec.describe NutriCalc::ClientSite do
  let(:fallback) { ->(_env) { [ 404, { "content-type" => "application/json" }, [ "{}" ] ] } }
  let(:request) { Rack::MockRequest.new(described_class.new(fallback, @root)) }
  let(:browser) { { "HTTP_ACCEPT" => "text/html" } }

  around do |example|
    Dir.mktmpdir do |root|
      @root = root
      Dir.mkdir(File.join(root, "assets"))
      File.write(File.join(root, "index.html"), "App")
      File.write(File.join(root, "assets/app-abc12345.js"), "script")
      Zlib::GzipWriter.open(File.join(root, "assets/app-abc12345.js.gz")) { |file| file.write("script") }
      example.run
    end
  end

  it "revalidates the shell on refresh and prevents third-party framing" do
    %w[/ /foods/2?meal=lunch /recipes/4 /public/recipes/4 /imports/9 /groceries/3 /price-checks].each do |route|
      response = request.get(route, browser)
      expect(response.body).to eq("App")
      expect(response["cache-control"]).to eq("no-cache")
      expect(response["content-security-policy"]).to include("frame-ancestors 'none'")
    end
    expect(request.head("/progress", browser).status).to eq(200)
  end

  it "uses compressed immutable fingerprinted assets" do
    response = request.get("/assets/app-abc12345.js", "HTTP_ACCEPT_ENCODING" => "gzip")
    expect(response["content-encoding"]).to eq("gzip")
    expect(response["cache-control"]).to include("immutable")
    expect(response["vary"]).to include("accept-encoding")
  end

  it "leaves writes, health checks, unknown routes, errors and missing assets outside the shell" do
    %w[/api/v1/missing /up /assets/missing.js /foods/missing.css /unknown /.vite/manifest.json].each do |route|
      expect(request.get(route, browser)["content-type"]).to eq("application/json")
    end
    expect(request.get("/assets/app-missing1.js", browser).status).to eq(404)
    expect(request.post("/foods", browser).status).to eq(404)
    expect(request.get("/foods").status).to eq(404)
  end
end
