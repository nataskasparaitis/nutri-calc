require "rails_helper"
require "erb"
require "yaml"

RSpec.describe "API deployment" do
  it "serves the health probe without unused Rails engines" do
    get "/up"
    expect(response).to have_http_status(:ok)
    engines = Rails.application.railties.map { |railtie| railtie.class.name }
    expect(engines & %w[ActionText::Engine ActionMailbox::Engine ActiveStorage::Engine]).to be_empty
  end

  it "renders the supplied deployment settings without embedding credentials" do
    settings = %w[DEPLOY_SERVER APP_HOST DEPLOY_IMAGE DEPLOY_REGISTRY DEPLOY_REGISTRY_USER DB_HOST SMTP_ADDRESS MAIL_FROM]
    allow(ENV).to receive(:fetch).and_call_original
    settings.each { |key| allow(ENV).to receive(:fetch).with(key).and_return("test-#{key.downcase}") }
    template = Rails.root.join("config/deploy.yml").read
    config = YAML.safe_load(ERB.new(template).result)
    expect(config.dig("servers", "web")).to eq([ "test-deploy_server" ])
    expect(config.dig("proxy", "host")).to eq("test-app_host")
    expect(config.dig("env", "clear", "DB_HOST")).to eq("test-db_host")
    expect(config.dig("env", "secret")).to include("NUTRI_CALC_DATABASE_PASSWORD", "SMTP_PASSWORD")
  end
end
