require "rails_helper"

RSpec.describe "Food categories" do
  let(:admin) { create(:user, admin: true) }

  before { post api_v1_session_path, params: { email: admin.email, password: admin.password }, as: :json }

  it "classifies new items and lets an administrator correct a category" do
    post api_v1_items_path, params: { name: "Ruginė duona" }, as: :json
    item = response.parsed_body.fetch("item")
    expect(item["category"]).to eq("bakery")
    patch api_v1_item_path(item["id"]), params: { category: "snacks" }, as: :json
    expect(response.parsed_body.dig("item", "category")).to eq("snacks")
    expect(Item.find(item["id"]).update(category: "everything")).to be(false)
  end

  it "filters before counting and paging all four collections" do
    [ "produce", "drinks" ].each do |category|
      food = create(:item, name: "Local #{category}", category: category)
      admin.favorite_items.create!(item: food)
      admin.food_log_entries.create!(item: food, grams: 20, eaten_on: Date.current)
    end
    root = "/api/v1/users/#{admin.id}"
    [ "/api/v1/items", "#{root}/items/recent", "#{root}/items/frequent", "#{root}/favorite_items" ].each do |path|
      get path, params: { category: "produce", search: "Local", per_page: 1 }
      body = response.parsed_body
      expect(body.dig("pagination", "total_entries")).to eq(1)
      item = body["items"] ? body["items"].first : body["favorite_items"].first["item"]
      expect(item["category"]).to eq("produce")
    end
  end

  it "uses precise shop paths, including the alcohol-free group, before name rules" do
    expect(Items::Category.for(name: "Unknown", category: "c/XYZ/gerimai/alus")).to eq("alcohol")
    expect(Items::Category.for(name: "Unknown", source_url: "https://shop/produktai/bakaleja/rice")).to eq("pantry")
    expect(Items::Category.for(name: "Beer", category: "alkoholiniai-ir-nealkoholiniai-gerimai/nealkoholiniai-gerimai")).to eq("drinks")
    expect(Items::Category.for(name: "Vanduo")).to eq("drinks")
    expect(Items::Category.for(name: "Alus")).to eq("alcohol")
    expect(Items::Category.for(name: "Nealkoholinis alus")).to eq("drinks")
    expect(Items::Category.for(name: "Unknown")).to eq("other")
  end
end
