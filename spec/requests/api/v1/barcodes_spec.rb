require "rails_helper"

RSpec.describe "Catalog barcodes" do
  let(:admin) { create(:user, :admin) }
  let(:path) { "/api/v1/items/barcode_lookup" }
  let(:barcode) { "0036000291452" }
  let(:attributes) { attributes_for(:item).merge(barcode: barcode) }
  let(:http) { instance_double(Net::HTTP).as_null_object }

  def log_in
    post api_v1_session_path, params: { email: admin.email, password: admin.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  def lookup(value = barcode, external: "true")
    get path, params: { barcode: value, external: external }
    response.parsed_body
  end

  it "requires a session and never sends invalid codes to a provider" do
    expect(Items::OpenFoodFacts).not_to receive(:for)
    lookup
    expect(response).to have_http_status(:unauthorized)
    log_in
    [ "00000000", "", "abc", "0036000291453", "../001234", "123456789" ].each do |bad|
      lookup(bad)
      expect(response).to have_http_status(:bad_request)
    end
    [ 123, [], {}, "bad" ].each do |bad|
      post api_v1_items_path, params: attributes.merge(barcode: bad), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(lookup(barcode, external: "false")["status"]).to eq("not_found")
  end

  it "preserves leading zeros, matches UPC and GTIN representations and allows replacement or removal" do
    log_in
    expect(Items::OpenFoodFacts).not_to receive(:for)
    post api_v1_items_path, params: attributes, as: :json
    expect(response).to have_http_status(:created)
    id = response.parsed_body.dig("item", "id")
    [ "036000291452", barcode, "0#{barcode}" ].each do |value|
      expect(lookup(value)).to include("status" => "local", "item" => include("barcode" => barcode, "id" => id))
    end

    post api_v1_items_path, params: attributes.merge(name: "Other", barcode: "036000291452"), as: :json
    expect(response).to have_http_status(:bad_request)
    patch api_v1_item_path(id), params: { barcode: "96385074" }, as: :json
    expect(lookup("96385074").dig("item", "id")).to eq(id)
    patch api_v1_item_path(id), params: { barcode: nil }, as: :json
    expect(lookup("96385074", external: "false")["status"]).to eq("not_found")
    create(:item, :deleted, barcode: barcode)
    expect(lookup(barcode, external: "false")["status"]).to eq("not_found")
    expect(create(:item, barcode: barcode)).to be_persisted
  end

  context "with explicit permission to ask Open Food Facts" do
    before do
      log_in
      allow(Net::HTTP).to receive(:new).with("world.openfoodfacts.org", 443).and_return(http)
    end

    def reply(body, status = "200")
      double(code: status, body: body)
    end

    it "caches attributed suggestions and leaves unknown nutrients missing without changing the catalog" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      product = {
        code: barcode, product_name_lt: "Pienas", product_name: "Milk", brands: "Test",
        nutriments: { "energy-kcal_100g" => 40, "fat_100g" => 0, "proteins_100g" => -1, "other" => 1, "salt_100g" => "?" }
      }
      expect(http).to receive(:get).once.with(
        start_with("/api/v3/product/#{barcode}?fields="), hash_including("User-Agent" => include("NutriCalc"))
      ).and_return(reply({ product: product }.to_json))
      expect do
        2.times do
          result = lookup
          expect(result["source"]).to include("Open Food Facts")
          expect(result["status"]).to eq("suggestion")
          expect(result["suggestion"]).to include("name" => "Pienas", "nutriments" => { "energy-kcal_100g" => 40, "fat_100g" => 0 })
        end
      end.not_to change(Item, :count)
    end

    it "requests the new label format and returns the declared unit in a read-only suggestion" do
      panel = { source: "packaging", preparation: "as_sold", per: "100ml", per_unit: "ml", per_quantity: 100,
        nutrients: { "energy-kcal" => { value: 46, unit: "kcal" }, salt: { value: 0, unit: "g" } } }
      product = { code: barcode, product_name: "Juice", quantity: "500 ml", nutrition: { input_sets: [ panel ] } }
      expect(http).to receive(:get).with(%r{fields=.*\bnutrition\b}, anything).and_return(reply({ product: product }.to_json))
      expect do
        expect(lookup.fetch("suggestion")).to include("name" => "Juice", "nutrition_data_per" => "100ml",
          "nutriments" => { "energy-kcal_100g" => 46, "salt_100g" => 0 })
      end.not_to change(Item, :count)
    end

    it "stops background requests when the provider rate limits the client" do
      allow(http).to receive(:get).and_return(reply("", "429"))
      expect(lookup).to include("status" => "unavailable", "blocked" => true)
    end

    it "distinguishes misses from errors and does not cache failures" do
      replies = [
        reply("", "503"), reply("not JSON"), reply("[]"), reply("{}"),
        reply({ product: { code: "96385074" } }.to_json), reply("", "404"), reply('{"status":"failure","result":{"id":"product_not_found"}}'),
        reply({ product: { code: barcode, product_name: "Tea" } }.to_json)
      ]
      allow(http).to receive(:get).and_return(*replies)
      5.times { expect(lookup["status"]).to eq("unavailable") }
      2.times { expect(lookup["status"]).to eq("not_found") }
      expect(lookup["suggestion"]).to include("name" => "Tea", "nutriments" => {})
    end

    it "allows manual entry after network failures" do
      allow(http).to receive(:get).and_raise(Net::ReadTimeout)
      expect(lookup["status"]).to eq("unavailable")
    end
  end
end
