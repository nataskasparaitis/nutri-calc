require "rails_helper"

RSpec.describe "Independent grocery checkboxes" do
  let(:owner) { create(:user) }
  let(:member) { create(:user) }
  let(:list) { GroceryList.create!(user: owner, name: "Home") }
  let!(:share) { list.grocery_members.create!(user: member, accepted_at: Time.current) }
  let(:path) { "/api/v1/grocery_lists/#{list.id}/grocery_items" }

  it "renames, removes and restores a shared line without losing its discussion or product" do
    item = list.grocery_items.create!(name: "Loaff", item: create(:item), unit: "packs", quantity: 1)
    item.grocery_comments.create!(user: owner, body: "Wholegrain")
    url = "#{path}/#{item.id}"
    sign_in_as(member)
    patch url, params: { name: "Loaf" }
    expect(response).to have_http_status(:conflict)
    patch url, params: { name: "Loaf", revision: item.revision }
    expect(json["item"]).to include("name" => "Loaf", "item_id" => item.item_id)
    patch url, params: { removed: true, revision: item.revision }, as: :json
    expect(response).to have_http_status(:conflict)
    patch url, params: { removed: true, revision: item.reload.revision }, as: :json
    expect(list.grocery_items.count).to eq(0)
    get "#{url}/comments"
    expect(response).to have_http_status(:not_found)
    undo = { removed: false, revision: item.reload.revision }
    share.destroy!
    patch url, params: undo, as: :json
    expect(response).to have_http_status(:not_found)
    sign_in_as(owner)
    patch url, params: undo, as: :json
    expect(list.grocery_items.sole.grocery_comments.sole.body).to eq("Wholegrain")
  end

  it "limits previews to one short line while preserving the original comment" do
    item = list.grocery_items.create!(name: "Bread")
    body = "Try  this\n" + "x" * 150
    comment = item.grocery_comments.create!(user: owner, body: body)
    sign_in_as(member)
    get path
    expect(json["items"].sole["discussion"]["preview"]).to eq("Try this " + "x" * 88 + "...")
    expect(comment.reload.body).to eq(body)
  end

  it "counts outstanding groceries across page boundaries" do
    sign_in_as(member)
    list.grocery_items.insert_all!(101.times.map { |i| { name: "Product #{i}", purchased: i < 100 } })
    get path, params: { per_page: 100 }
    expect(json["items"].pluck("purchased")).to eq([ true ] * 100)
    expect(json["remaining"]).to eq(1)
    list.grocery_items.last.update!(purchased: true)
    get path, params: { per_page: 100 }
    expect(json["remaining"]).to eq(0)
  end

  it "keeps comments in order within one item and rechecks access after removal" do
    apple = list.grocery_items.create!(name: "Apple")
    pear = list.grocery_items.create!(name: "Pear")
    url = "#{path}/#{apple.id}/comments"
    sign_in_as(owner)
    post url, params: { body: " " }
    expect(response).to have_http_status(:bad_request)
    post url, params: { body: "Buy two" }
    sign_in_as(member)
    post url, params: { body: "We have some" }
    get path
    expect(json["items"].first["discussion"]).to eq("count" => 2, "preview" => "We have some")
    expect(json["items"].last["discussion"]).to be_nil
    patch "#{path}/#{apple.id}", params: { purchased: true }, as: :json
    get url
    expect(json["comments"].pluck("nickname")).to eq([ owner.nickname, member.nickname ])
    get "#{path}/#{pear.id}/comments"
    expect(json["comments"]).to be_empty
    share.destroy!
    get url
    expect(response).to have_http_status(:not_found)
  end

  it "lets members explicitly choose an item or group and flags incompatible units" do
    item = create(:item, package_weight_grams: 500)
    line = list.grocery_items.create!(name: "Bread")
    url = "#{path}/#{line.id}/link"
    sign_in_as(member)
    data = { item_id: item.id, quantity: 600, unit: "grams" }
    patch url, params: data
    expect(json.dig("item", "needs_review")).to be(false)
    patch url, params: data.merge(unit: "ml")
    expect(json.dig("item", "needs_review")).to be(true)
    patch url, params: data.merge(unit: "packs")
    expect(json.dig("item", "needs_review")).to be(false)
    item.update!(deleted_at: Time.current)
    expect(line.reload.needs_review?).to be(true)
    group = AlternativeGroup.create!(unit: "kg", name: "Bread")
    patch url, params: { alternative_group_id: group.id, quantity: 250, unit: "grams" }
    expect(json.dig("item", "needs_review")).to be(false)
    [ { unit: "oz" }, { unit: "pieces", quantity: 1.1 }, { alternative_group_id: group.id } ].each do |values|
      patch url, params: data.merge(values)
      expect(response).to have_http_status(:bad_request)
    end
    share.destroy!
    patch url, params: data
    expect(response).to have_http_status(:not_found)
  end

  it "guards stale changes and unlinks without replacing the checklist line" do
    sign_in_as(owner)
    line = list.grocery_items.create!(name: "Loaf")
    url = "#{path}/#{line.id}/link"
    patch url, params: { unlink: true, item_id: 1 }, as: :json
    expect(response).to have_http_status(:bad_request)
    stale = line.revision
    food = create(:item, image_url: "https://example.test/loaf.jpg")
    patch url, params: { item_id: food.id, unit: "packs", quantity: 1, revision: stale }
    expect(json.fetch("item")).to include("linked_name" => food.name, "image_url" => food.image_url)
    sign_in_as(member)
    patch url, params: { unlink: true, revision: stale }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(line.reload.item_id).to be_present
    patch url, params: { unlink: true, revision: line.revision }, as: :json
    expect(json["item"]).to include("name" => "Loaf", "purchased" => false, "item_id" => nil, "needs_review" => true)
  end

  it "preserves both contributions and assigns explicit purchase states" do
    sign_in_as(owner)
    post path, params: { name: "   " }
    expect(response).to have_http_status(:bad_request)
    post path, params: { name: "Kitchen towels" }
    url = "#{path}/#{json.dig("item", "id")}"
    sign_in_as(member)
    post path, params: { name: "Jam" }
    get path
    expect(json["items"].pluck("name")).to eq([ "Kitchen towels", "Jam" ])
    [ true, true, false ].each do |state|
      patch url, params: { purchased: state }, as: :json
      expect(json.dig("item", "purchased")).to be(state)
    end
    patch url, params: { purchased: "false" }, as: :json
    expect(response).to have_http_status(:bad_request)
    elsewhere = GroceryList.create!(user: member, name: "Garden").grocery_items.create!(name: "Tools")
    patch "#{path}/#{elsewhere.id}", params: { purchased: true }, as: :json
    expect(response).to have_http_status(:not_found)
    share.destroy!
    get path
    expect(response).to have_http_status(:not_found)
  end
end
