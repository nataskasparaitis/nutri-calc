require "rails_helper"

RSpec.describe "Nutrition review" do
  let(:admin) { create(:user, admin: true) }
  let(:path) { "/api/v1/nutrition_matches" }
  let(:item) { create(:item, carbohydrate_per_100g: nil) }
  let(:donor) { create(:item, carbohydrate_per_100g: 5) }
  let(:panel) { { carbohydrate_per_100g: 5, salt_per_100g: 0.1 } }
  let(:proposal) { propose(item, panel) }

  def propose(food, nutrients, source: "rimi", name: food.name, url: product_url)
    Catalog::NutritionFill.new(food, source: source, name: name, url: url, nutrients: nutrients)
      .call(dry_run: false, reason: "similar_product")
    NutritionMatch.last
  end

  def decide(match, decision = "accept")
    patch "#{path}/#{match.id}", params: { decision: decision }, as: :json
  end

  it "keeps the queue and all decisions admin-only" do
    user = create(:user)
    sign_in_as(user)
    get path
    expect(response).to have_http_status(:forbidden)
    decide(proposal)
    expect(response).to have_http_status(:forbidden)
    expect { Catalog::MatchReview.new(proposal).decide!("dismiss", user) }.to raise_error(Users::Errors::AccessDenied)
    expect(proposal.reload.state).to eq("pending")
  end

  it "paginates evidence and accepts only missing fields once" do
    sign_in_as(admin)
    proposal
    other = Item.create!(name: "Milk", calories_per_100ml: 0)
    propose(other, { fat_per_100ml: 3 })
    get "/api/v1/catalog_runs"
    expect(json["pending_nutrition"]).to eq(2)
    get path, params: { per_page: 1 }
    expect(json["matches"].sole).to include("can_accept" => true, "unit" => "g", "proposed" => panel.stringify_keys)
    expect(json["pagination"]["total_entries"]).to eq(2)
    get path, params: { page: 2, per_page: 1 }
    expect(json["matches"].sole).to include("unit" => "ml", "current" => { "calories_per_100ml" => 0 })
    decide(proposal, "other")
    expect(response).to have_http_status(:bad_request)
    decide(proposal)
    expect(json["state"]).to eq("accepted")
    expect(proposal.reload.reviewer).to eq(admin)
    expect(item.reload).to have_attributes(carbohydrate_per_100g: 5, salt_per_100g: 0.01)
    decide(proposal, "dismiss")
    expect(response).to have_http_status(:conflict)
  end

  it "rejects stale targets, retired foods and mismatched units but allows dismissal" do
    sign_in_as(admin)
    proposal
    item.update!(carbohydrate_per_100g: 2)
    decide(proposal)
    expect(response).to have_http_status(:conflict)
    decide(proposal, "dismiss")
    expect(json["state"]).to eq("dismissed")
    expect(item.reload.carbohydrate_per_100g).to eq(2)
    mismatch = propose(item, { fat_per_100ml: 2 })
    get path
    expect(json["matches"].sole).to include("can_accept" => false, "source_unit" => "ml")
    decide(mismatch)
    expect(response).to have_http_status(:conflict)
    item.update!(deleted_at: Time.current)
    decide(mismatch)
    expect(response).to have_http_status(:conflict)
    get path
    expect(json["matches"]).to eq([])
  end

  it "rechecks the catalog source when accepting an inferred match" do
    sign_in_as(admin)
    food = Item.create!(name: "Plain")
    candidate = propose(food, { carbohydrate_per_100g: 5 }, source: "catalog", name: donor.name, url: "/foods/#{donor.id}")
    get path
    expect(json["matches"].sole.fetch("can_accept")).to be(true)
    donor.update!(carbohydrate_per_100g: 2)
    decide(candidate)
    expect(response).to have_http_status(:conflict)
    donor.update!(carbohydrate_per_100g: 5)
    decide(candidate)
    expect(food.reload.carbohydrate_per_100g).to eq(5)
  end
end
