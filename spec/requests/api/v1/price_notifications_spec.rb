require "rails_helper"

RSpec.describe "Watch transitions" do
  let(:owner) { create(:user) }
  let(:listing) { create(:store_item, item: create(:item, package_weight_grams: 500), package_weight_grams: 500) }
  let(:path) { "/api/v1/price_notifications" }

  def observe(cents, **extra)
    row = create(:item_price, store_item: listing, price_cents: cents, **extra)
    EvaluateWatchesJob.perform_now(row.id)
    row
  end

  it "notifies on entry and re-entry only, protecting another user's inbox" do
    sign_in_as(owner)
    PriceWatch.create!(user: owner, item: listing.item, unit: "kg", target_cents: 500)
    PriceWatch.create!(user: owner, item: listing.item, unit: "pack", target_cents: 500, paused: true)
    first = observe(250)
    EvaluateWatchesJob.perform_now(first.id)
    observe(240)
    observe(300)
    observe(249)
    EvaluateWatchesJob.perform_now(first.id)
    get path
    expect(json["notifications"].size).to eq(2)
    url = "#{path}/#{json["notifications"].first["id"]}"
    patch url
    expect(json.dig("notification", "read_at")).to be_present
    sign_in_as(create(:user))
    patch url
    expect(response).to have_http_status(:not_found)
    get path
    expect(json["notifications"]).to be_empty
  end

  it "does not invent discounts or include stale and ineligible offers" do
    PriceWatch.create!(user: owner, item: listing.item, unit: "pack")
    PriceWatch.create!(user: owner, item: listing.item, unit: "pack", target_cents: 90)
    observe(150, checked_at: 4.days.ago, discount_price_cents: 50)
    observe(150, discount_price_cents: 40, loyalty: "aciu")
    observe(150, discount_price_cents: 40, valid_until: 1.hour.ago)
    expect(PriceNotification.count).to eq(0)
    observe(150, discount_price_cents: 80)
    expect(PriceNotification.count).to eq(2)
  end

  it "reconciles delayed jobs, including a return to the qualifying range" do
    PriceWatch.create!(user: owner, item: listing.item, unit: "pack", target_cents: 150)
    observe(100, checked_at: 5.minutes.ago)
    higher = create(:item_price, store_item: listing, price_cents: 200, checked_at: 4.minutes.ago)
    back = create(:item_price, store_item: listing, price_cents: 100, checked_at: 3.minutes.ago)
    EvaluateWatchesJob.perform_now(back.id)
    EvaluateWatchesJob.perform_now(higher.id)
    EvaluateWatchesJob.perform_now(back.id)
    create(:item_price, store_item: listing, price_cents: 120, checked_at: 2.minutes.ago)
    observe(125)
    expect(PriceNotification.count).to eq(2)
  end
end
