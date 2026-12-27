require "rails_helper"

RSpec.describe "Private import previews" do
  let(:admin) { create(:user, admin: true) }
  let(:store) { create(:store) }
  let(:path) { "/api/v1/retail_imports" }
  let(:category) { "https://www.rimi.lt/e-parduotuve/lt/produktai/duonos-gaminiai-/c/SH-3" }

  before do
    sign_in_as(admin)
    allow_any_instance_of(Retail::Client).to receive(:download).and_raise(Retail::Client::Missing)
  end

  def start(url)
    post path, params: { url: url, store_id: store.id }
    expect(response).to have_http_status(:accepted)
    json.dig("import", "id")
  end

  it "suggests a confirmed alias from the catalog without selecting or publishing it" do
    food = create(:item, name: "Cheese sticks", package_weight_grams: 100)
    create(:store_item, item: food, original_name: "PIK-NIK sūrio lazdelės, 100g")
    allow(Retail::Rimi).to receive(:read).and_return(
      { name: "Lazdelės sūrio Piknik, 100 g", package_weight_grams: 100, external_id: "150511" }
    )
    expect { RetailPreviewJob.perform_now(start(product_url)) }.not_to change(StoreItem, :count)
    evidence = ImportRow.last.evidence
    expect(evidence.fetch("matched_id")).to be_nil
    expect(evidence.fetch("candidates").first.fetch("id")).to eq(food.id)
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
    expect(json["rows"].first["missing"]).to eq(Item::NUTRIENTS.map(&:to_s))
    expect(json["rows"].first.dig("proposal", "unverified_label")).to include("calories" => 276)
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

  it "retries malformed rows and allows recovery after a worker failure" do
    id = start(product_url)
    invalid = Nokogiri::HTML('<script type="application/ld+json">{"sku":"150511","name":"Bread","offers":[]}</script>')
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(invalid)
    RetailPreviewJob.perform_now(id)
    batch = RetailImport.find(id)
    expect(batch.import_rows.sole.state).to eq("failed")
    post "#{path}/#{id}/retry_failed"
    allow(Retail::Rimi).to receive(:read).and_raise(RuntimeError, "worker interrupted")
    expect { RetailPreviewJob.perform_now(id) }.to raise_error(RuntimeError)
    expect(batch.reload.state).to eq("failed")
    post "#{path}/#{id}/retry_failed"
    allow(Retail::Rimi).to receive(:read).and_return(name: "Bread", external_id: "150511")
    RetailPreviewJob.perform_now(id)
    expect(batch.import_rows.reload.sole.state).to eq("preview")
    expect(batch.reload.state).to eq("ready")
  end

  it "allows reclaiming an abandoned batch and fences off the previous worker" do
    id = start(product_url)
    batch = RetailImport.find(id)
    allow(Retail::Rimi).to receive(:read) do
      batch.update_columns(state: "running", updated_at: 31.minutes.ago)
      post "#{path}/#{id}/retry_failed"
      expect(response).to have_http_status(:accepted)
      { name: "Old data", external_id: "150511" }
    end
    RetailPreviewJob.perform_now(id)
    expect(batch.reload.state).to eq("queued")
    expect(batch.import_rows.sole.state).to eq("pending")
    batch.update_columns(state: "cancelled")
    expect(batch.retryable?).to be(false)
  end
end
