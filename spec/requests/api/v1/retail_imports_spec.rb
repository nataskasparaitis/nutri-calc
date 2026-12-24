require "rails_helper"

RSpec.describe "Private import previews" do
  let(:admin) { create(:user, admin: true) }
  let(:store) { create(:store) }
  let(:path) { "/api/v1/retail_imports" }
  let(:category) { "https://www.rimi.lt/e-parduotuve/lt/produktai/duonos-gaminiai-/c/SH-3" }

  before { sign_in_as(admin) }

  def start(url)
    post path, params: { url: url, store_id: store.id }
    expect(response).to have_http_status(:accepted)
    json.dig("import", "id")
  end

  it "previews five saved breads, retries only failures and never publishes" do
    ids = %w[150511 285343 299861 4002308 928472]
    allow_any_instance_of(Retail::Discover).to receive(:call).and_return(urls: ids.map { |i| product_url(i) }, complete: false)
    calls = []
    allow_any_instance_of(Retail::Client).to receive(:get) do |_, url|
      calls << url
      raise Retail::Client::Failure if calls.size == 2

      sample_page(url.split("/").last)
    end
    id = start(category)
    post "#{path}/#{id}/retry_failed"
    expect(response).to have_http_status(:bad_request)
    expect { 2.times { RetailPreviewJob.perform_now(id) } }.not_to change(Item, :count)
    get "#{path}/#{id}", params: { per_page: 2 }
    expect(json["rows"].last["state"]).to eq("failed")
    expect(json["rows"].first["missing"]).to eq([ "fiber_per_100g" ])
    post "#{path}/#{id}/retry_failed"
    expect { RetailPreviewJob.perform_now(id) }.not_to change(ItemPrice, :count)
    expect(calls.size).to eq(6)
    expect(RetailImport.find(id).status["counts"]).to eq("preview" => 5)
    sign_in_as(create(:user, admin: true))
    get "#{path}/#{id}"
    expect(response).to have_http_status(:not_found)
  end

  it "supports one product and checks permissions at execution" do
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(sample_page)
    RetailPreviewJob.perform_now(start(product_url))
    expect(ImportRow.last.proposal["external_id"]).to eq("150511")
    id = start(product_url)
    admin.update!(admin: false)
    expect { RetailPreviewJob.perform_now(id) }.not_to change(ImportRow, :count)
    expect(RetailImport.find(id).state).to eq("cancelled")
    post path
    expect(response).to have_http_status(:forbidden)
  end

  it "rejects mismatched and disabled stores" do
    post path, params: { store_id: store.id, url: "https://invalid.example/" }
    expect(response).to have_http_status(:bad_request)
    store.update!(enabled: false)
    post path, params: { store_id: store.id, url: category }
    expect(response).to have_http_status(:bad_request)
  end
end
