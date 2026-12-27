require "rails_helper"

RSpec.describe "Nutrition references during import" do
  let(:admin) { create(:user, admin: true) }
  let(:store) { Store.find_or_create_by!(source: "rimi", area: "") }
  let(:run) { CatalogRun.reserve!(store: store, user: admin, operation: "import", dry_run: false) }
  let(:record) do
    { external_id: "45", source_url: product_url("45"), name: "Pepper sauce 85 ml", package_volume_ml: 85,
      unverified_label: { calories: 18, salt: 0 }, price: { price_cents: 200 } }
  end
  let(:path) { "/api/v1/nutrition_matches" }

  before { sign_in_as(admin) }

  def publish(data = record)
    Catalog::Publisher.new(run).call(data, Time.current)
  end

  def decide(match, decision)
    patch "#{path}/#{match.id}", params: { decision: decision }, as: :json
  end

  it "keeps an unknown unit out of totals, requires a deliberate admin choice and retains the price" do
    expect(publish).to eq("created")
    listing = StoreItem.find_by!(store: store)
    item = listing.item
    expect(item.slice(*Item::LABEL_FIELDS).compact).to be_empty
    expect(listing.item_prices.sole.price_cents).to eq(200)
    expect(Catalog::RecoverNutrition.call(listing, record, dry_run: false)).to eq("review")
    expect(Catalog::ProductUpdate.new(listing, record).call(dry_run: false)).to eq("review")
    match = NutritionMatch.pending.sole
    get path
    expect(json["matches"].sole).to include("can_accept" => true, "source_unit" => nil, "unit" => nil,
      "reason" => "unknown_unit", "proposed" => { "calories" => 18, "salt" => 0 })
    Catalog::LabelAudit.new.each { |_, row| expect(row[:issues]).to include("unknown_unit") }
    decide(match, "accept")
    expect(response).to have_http_status(:bad_request)
    decide(match, "accept_g")
    expect(response).to have_http_status(:ok)
    expect(item.reload).to have_attributes(calories_per_100g: 18, salt_per_100g: 0,
      calories_per_100ml: nil, package_volume_ml: 85)
    expect(item.nutrition_source).to include("unit" => "g", "status" => "verified")
    expect(Catalog::RecoverNutrition.call(listing.reload, record, dry_run: false)).to eq("unchanged")
    expect(NutritionMatch.pending).to be_empty
  end

  it "uses a verified volume reference, protects even empty fields and permits photo refreshes" do
    publish
    listing = StoreItem.find_by!(store: store)
    decide(NutritionMatch.pending.sole, "accept_ml")
    item = listing.item.reload
    expect(item.calories_per_100ml).to eq(18)
    update = { protein_per_100ml: 2, calories_per_100ml: 77, image_url: "https://example.com/new.jpg" }
    expect(Catalog::ProductUpdate.new(listing, update).call(dry_run: false)).to eq("updated")
    expect(item.reload).to have_attributes(calories_per_100ml: 18, protein_per_100ml: nil, image_url: update[:image_url])
    expect(Catalog::RecoverNutrition.call(listing, update, dry_run: false)).to eq("review")
    expect(item.reload.protein_per_100ml).to be_nil
    expect(NutritionMatch.pending.sole.reason).to eq("previously_cleared")
  end

  it "checks the original listing, rejects stale or invalid evidence and remembers dismissal" do
    publish
    listing = StoreItem.find_by!(store: store)
    match = NutritionMatch.pending.sole
    listing.update!(original_name: "Another product")
    decide(match, "accept_ml")
    expect(response).to have_http_status(:conflict)
    listing.update!(original_name: record[:name])
    decide(match, "dismiss")
    Catalog::RecoverNutrition.call(listing, record, dry_run: false)
    expect(NutritionMatch.pending).to be_empty
    [ { salt: 101 }, { salt: 0.001 }, { name: 7 }, { protein: 75, fat: 35 } ].each do |bad|
      match.proposed = bad
      expect(Catalog::UnitReview.new(match).compatible?(listing.item)).to be(false)
    end
    listing.item.update!(salt_per_100g: 2)
    expect(Catalog::UnitReview.new(match).compatible?(listing.item)).to be(false)
    expect(Catalog::UnitReview.queue(listing, record)).to be_nil
  end

  it "flags contradictory sizes and protects labels created or cleared by admins" do
    expect(publish(record.merge(package_volume_ml: 850))).to eq("review")
    explicit = record.except(:unverified_label).merge(calories_per_100g: 18, review_quantity: false)
    expect(publish(explicit.merge(package_volume_ml: 850))).to eq("review")
    item = Items::Create.for(creator: admin, attributes: { name: "Sauce", calories_per_100ml: 18 })
    expect(item.nutrition_source).to include("status" => "manual", "unit" => "ml")
    listing = create(:store_item, item: item)
    expect(Catalog::ProductUpdate.new(listing, record.merge(package_volume_ml: 850)).call(dry_run: false)).to eq("review")
    Items::Update.for(user: admin, id: item.id, attributes: { calories_per_100ml: nil })
    expect(Catalog::RecoverNutrition.call(listing.reload, record, dry_run: false)).to eq("unchanged")
    expect(item.reload.calories_per_100ml).to be_nil
    expect(NutritionMatch.pending).to be_empty
  end

  it "preserves explicit labels with independent units and leaves a dry run clean" do
    expect(publish(record.except(:unverified_label).merge(calories_per_100g: 18))).to eq("created")
    expect(StoreItem.find_by!(store: store).item.nutrition_source).to include("unit" => "g", "status" => "imported")
    listing = create(:store_item, item: create(:item, **Item::NUTRIENTS.index_with(nil)))
    expect(Catalog::RecoverNutrition.call(listing, record, dry_run: true)).to eq("review")
    expect(NutritionMatch.count).to eq(0)
    expect(Retail::Label.reference({}, "ml")).to eq({})
    expect(publish(record.except(:unverified_label).merge(external_id: "46", name: "Pepper juice", calories_per_100ml: 6))).to eq("created")
  end
end
