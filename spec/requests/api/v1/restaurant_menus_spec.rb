require "rails_helper"

RSpec.describe "Restaurant menus" do
  let(:admin) { create(:user, :admin) }
  let(:user) { create(:user) }
  let(:catalog) { "/api/v1/items" }
  let(:account) { "/api/v1/users/#{user.id}" }
  let(:diary) { "#{account}/food_log_entries" }
  let(:label) do
    { name: "Toasted sandwich", category: "restaurants", restaurant: "Corner Cafe",
      calories_per_portion: 556, protein_per_portion: 25, fat_per_portion: 28,
      carbohydrate_per_portion: 46, salt_per_portion: 2.4 }
  end
  let(:burger) { Item.create!(**label) }
  let(:day) { "2027-01-02" }

  it "lists distinct menus before search and pagination and scopes them to each collection" do
    food = create(:item)
    other = Item.create!(**label.merge(name: "Soup", restaurant: "Table One"))
    burger
    get catalog, params: { category: "restaurants", restaurant: "Corner Cafe", search: "sandwich", per_page: 1 }
    expect(json["available_restaurants"]).to eq([ "Corner Cafe", "Table One" ])
    expect(json["items"].pluck("id")).to eq([ burger.id ])
    get catalog, params: { groceries_only: true }
    expect(json["items"].pluck("id")).to eq([ food.id ])
    sign_in_as(user)
    post "#{account}/favorite_items", params: { item_id: burger.id }, as: :json
    get "#{account}/favorite_items", params: { category: "restaurants", restaurant: other.restaurant }
    expect(json["favorite_items"]).to eq([])
    expect(json["available_restaurants"]).to eq([ burger.restaurant ])
    post diary, params: { item_id: burger.id, portions: 1, eaten_on: day }, as: :json
    %w[recent frequent].each do |view|
      get "#{account}/items/#{view}", params: { category: "restaurants", restaurant: burger.restaurant }
      expect(json["available_restaurants"]).to eq([ burger.restaurant ])
      expect(json["items"].pluck("id")).to eq([ burger.id ])
    end
  end

  it "lets admins publish portion labels without inventing gram or volume values" do
    sign_in_as(user)
    post catalog, params: label, as: :json
    expect(response).to have_http_status(:forbidden)
    sign_in_as(admin)
    post catalog, params: label.merge(restaurant: " Corner   Cafe ", salt_per_portion: nil), as: :json
    expect(response).to have_http_status(:created)
    item = json.fetch("item")
    expect(item).to include("restaurant" => "Corner Cafe", "salt_per_portion" => nil, "calories_per_portion" => 556)
    expect(item).not_to have_key("calories_per_100g")
    path = "#{catalog}/#{item.fetch("id")}"
    patch path, params: { protein_per_portion: 123.6 }, as: :json
    expect(json["item"]["protein_per_portion"]).to eq(123.6)
    patch path, params: { category: "other", restaurant: nil }, as: :json
    expect(response).to have_http_status(:bad_request)
    [ { restaurant: " " }, { calories_per_100ml: 22 }, { calories_per_100g: 200 }, { protein_per_portion: -1 },
      { serving_name: "Slice", serving_grams: 100 }, { calories_per_portion: 10_000 }, { category: "bakery" } ].each do |attrs|
      post catalog, params: label.merge(name: "Bad label").merge(attrs), as: :json
      expect(response).to have_http_status(:bad_request)
    end
  end

  it "scales, edits, copies and reports saved portions without re-reading a changed label" do
    get "#{catalog}/#{burger.id}/nutrition", params: { portions: 0.5 }
    expect(json["nutrition"]).to include("calories" => 278, "salt" => 1.2)
    sign_in_as(user)
    post diary, params: { item_id: burger.id, portions: 1.5, eaten_on: day }, as: :json
    entry = json.fetch("food_log_entry")
    expect(entry["portions"]).to eq(1.5)
    expect(entry["nutrition"]).to include("calories" => 834, "protein" => 37.5)
    expect(entry).not_to have_key("grams")
    burger.update!(calories_per_portion: 900)
    target = "#{diary}/#{entry.fetch("id")}"
    patch target, params: { portions: 0.5 }, as: :json
    expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(278)
    post "#{target}/duplicate", params: { to: "2027-01-03" }, headers: { "Idempotency-Key" => "menu" }, as: :json
    copy = user.food_log_entries.find(json.fetch("entry_ids").sole)
    expect(copy.portions).to eq(0.5)
    expect(copy.nutrition["calories"]).to eq(278)
    totals = Users::Nutrition::Report.for(user: user, dates: [ copy.eaten_on ])
    expect(totals.fetch(copy.eaten_on)[:totals]["calories"]).to eq(278)
  end

  it "flags component estimates in the menu and preserves their status in diary snapshots" do
    burger.update!(nutrition_source: { "components" => [ "roll", "cheese" ] }, menu_note: "Excludes sauces")
    get "#{catalog}/#{burger.id}"
    expect(json["item"]).to include("menu_estimate" => true, "menu_note" => "Excludes sauces")
    sign_in_as(user)
    post diary, params: { item_id: burger.id, portions: 1, eaten_on: day }, as: :json
    expect(json.dig("food_log_entry", "estimated")).to be(true)
    sign_in_as(admin)
    patch "#{catalog}/#{burger.id}", params: { calories_per_portion: 510 }, as: :json
    expect(json["item"]).not_to have_key("menu_estimate")
    expect(json["item"]).not_to have_key("menu_note")
    expect(user.food_log_entries.sole.nutrition_snapshot["estimated"]).to be(true)
  end

  it "keeps partial publisher estimates separate from measured diary repairs" do
    burger.update!(salt_per_portion: nil)
    earlier = user.food_log_entries.create!(item: burger, portions: 1, eaten_on: day)
    burger.update!(nutrition_source: { "estimated" => true }, salt_per_portion: 1.2)
    Nutrition::DiaryRepair.for_item(burger.id)
    expect(earlier.reload.nutrition["salt"]).to be_nil
    burger.update!(salt_per_portion: nil)
    sign_in_as(user)
    post diary, params: { item_id: burger.id, portions: 1, eaten_on: day }, as: :json
    entry = json.fetch("food_log_entry")
    expect(entry).to include("estimated" => true)
    expect(entry.fetch("item")).to include("menu_estimate" => true)
    patch "#{diary}/#{entry.fetch("id")}", params: { portions: 0.5 }, as: :json
    expect(json["food_log_entry"]).to include("estimated" => true, "nutrition" => include("salt" => nil, "calories" => 278))
    post "#{diary}/#{entry.fetch("id")}/duplicate", params: { to: "2027-01-03" }, headers: { "Idempotency-Key" => "estimate" }, as: :json
    copy = user.food_log_entries.find(json.fetch("entry_ids").sole)
    expect(copy.nutrition_snapshot["estimated"]).to be(true)
    expect(copy.nutrition["salt"]).to be_nil
  end

  it "weighs a reference-only dish without applying per-100 g nutrients to old orders" do
    dish = Item.create!(category: "restaurants", restaurant: "Cafe", name: "Wrap")
    old = user.food_log_entries.create!(item: dish, portions: 1, eaten_on: day)
    dish.update!(nutrition_source: { "unit" => "g" }, calories_per_100g: 218, protein_per_100g: 10)
    Nutrition::DiaryRepair.for_item(dish.id)
    expect(old.reload.nutrition["calories"]).to be_nil
    get "#{catalog}/#{dish.id}"
    expect(json["item"]).to include("menu_basis" => "grams", "calories_per_100g" => 218)
    get "#{catalog}/#{dish.id}/nutrition", params: { grams: 150 }
    expect(json["nutrition"]).to include("calories" => 327, "salt" => nil)
    sign_in_as(user)
    post diary, params: { item_id: dish.id, portions: 1, eaten_on: day }, as: :json
    expect(response).to have_http_status(:bad_request)
    post diary, params: { item_id: dish.id, grams: 150, eaten_on: day }, as: :json
    expect(json.dig("food_log_entry", "nutrition", "protein")).to eq(15)
    sign_in_as(admin)
    patch "#{catalog}/#{dish.id}", params: { calories_per_100g: 222 }, as: :json
    expect(dish.reload).to be_weighed_menu
    expect(dish).to be_protected_label
  end

  context "personal ingredient estimates" do
    let(:order) { Item.create!(category: "restaurants", restaurant: "Corner Cafe", name: "Smoothie") }
    let(:fruit) { create(:item, calories_per_100g: 75) }
    let(:milk) { Item.create!(name: "Milk", calories_per_100ml: 60, fat_per_100ml: 3) }
    let(:rows) do
      [
        { item_id: fruit.id, grams: 200, ingredient_version: fruit.ingredient_version, calories: 5000 },
        { item_id: milk.id, millilitres: 150, ingredient_version: milk.ingredient_version }
      ]
    end
    let(:data) { { item_id: order.id, portions: 0.5, eaten_on: day, menu_yield: 2, menu_components: rows } }

    before { sign_in_as(user) }

    it "scales the measured batch, keeps gaps, and preserves the estimate on edit and copy" do
      post diary, params: data, as: :json
      expect(response).to have_http_status(:created)
      entry = json.fetch("food_log_entry")
      expect(entry).to include("menu_yield" => 2, "estimated" => true)
      expect(entry["nutrition"]).to include("calories" => 60, "fat" => 1.13, "salt" => nil)
      expect(entry["menu_components"].last).to include("millilitres" => 150)
      expect(order.reload.calories_per_portion).to be_nil
      expect(DiaryNutritionGap.entries_for(order.id)).to be_empty
      fruit.update!(calories_per_100g: 140)
      target = "#{diary}/#{entry.fetch("id")}"
      patch target, params: { portions: 1.5 }, as: :json
      expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(180)
      post "#{target}/duplicate", params: { to: "2027-01-03" }, headers: { "Idempotency-Key" => "estimate" }, as: :json
      copy = user.food_log_entries.find(json.fetch("entry_ids").sole)
      expect(copy.nutrition_snapshot["menu_yield"]).to eq(2)
      expect(copy.nutrition["calories"]).to eq(180)
      patch target, params: { menu_yield: 3 }, as: :json
      expect(response).to have_http_status(:bad_request)
    end

    it "allows logging without an estimate but detects changes to an ingredient" do
      post diary, params: data.except(:menu_components, :menu_yield), as: :json
      expect(json.dig("food_log_entry", "nutrition", "calories")).to be_nil
      fruit.update!(calories_per_100g: 90)
      post diary, params: data, as: :json
      expect(response).to have_http_status(:conflict)
    end

    it "rejects invalid batches, units, non-groceries and overrides of known labels" do
      unknown = create(:item, calories_per_100g: nil)
      combo = Item.create!(category: "restaurants", restaurant: "Corner Cafe", name: "Set", nutrition_source: { "configurable" => true })
      [ { menu_yield: 0 }, { menu_yield: 1.001 }, { item_id: burger.id }, { item_id: combo.id }, { item_id: fruit.id },
        { item_id: nil }, { menu_components: rows * 2 }, { menu_components: [ rows.last.except(:millilitres).merge(grams: 100) ] },
        { menu_components: [ { item_id: unknown.id, ingredient_version: unknown.ingredient_version, grams: 30 } ] },
        { menu_components: [ { item_id: burger.id, portions: 1 } ] } ].each do |change|
        post diary, params: data.merge(change), as: :json
        expect(response).to have_http_status(:bad_request)
      end
      expect(user.food_log_entries).to be_empty
    end
  end

  context "configured meals" do
    let(:combo) { Item.create!(category: "restaurants", restaurant: burger.restaurant, name: "Lunch", nutrition_source: { "configurable" => true }) }
    let(:side) do
      Item.create!(category: "restaurants", restaurant: burger.restaurant, name: "Side",
        nutrition_source: { "unit" => "g" }, calories_per_100g: 140)
    end
    let(:parts) { [ { item_id: burger.id, portions: 1 }, { item_id: side.id, grams: 50 } ] }

    it "limits choices to the same menu and preserves the selected quantities through edits and copies" do
      Item.create!(**label.merge(name: "Other", restaurant: "Other"))
      side
      get "#{catalog}/#{combo.id}"
      expect(json.dig("item", "menu_choices").pluck("id")).to match_array([ burger.id, side.id ])
      sign_in_as(user)
      post diary, params: { item_id: combo.id, portions: 1, menu_components: parts, eaten_on: day }, as: :json
      entry = json.fetch("food_log_entry")
      expect(entry.fetch("nutrition")).to include("calories" => 626, "protein" => nil)
      expect(entry["menu_components"].last).to include("grams" => 50)
      expect(entry["estimated"]).to be(true)
      burger.update!(calories_per_portion: 700)
      target = "#{diary}/#{entry.fetch("id")}"
      patch target, params: { portions: 0.5 }, as: :json
      expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(313)
      post "#{target}/duplicate", params: { to: "2027-01-03" }, headers: { "Idempotency-Key" => "meal" }, as: :json
      copy = user.food_log_entries.find(json.fetch("entry_ids").sole)
      expect(copy.nutrition_snapshot["menu_components"].pluck("name")).to eq([ burger.name, side.name ])
      expect(copy.nutrition["calories"]).to eq(313)
    end

    it "accepts a measured share of a known portion only for an assortment" do
      combo.update!(nutrition_source: { "configurable" => true, "assortment" => true })
      sign_in_as(user)
      data = { item_id: combo.id, portions: 1, eaten_on: day, menu_components: [ { item_id: burger.id, grams: 30 } ] }
      post diary, params: data, as: :json
      expect(response).to have_http_status(:bad_request)
      burger.update!(package_weight_grams: 120)
      get "#{catalog}/#{combo.id}"
      expect(json.dig("item", "menu_assortment")).to be(true)
      expect(json.dig("item", "menu_choices").sole["package_weight_grams"]).to eq(120)

      post diary, params: data, as: :json
      expect(json.dig("food_log_entry", "menu_components").sole).to include("grams" => 30)
      expect(json.dig("food_log_entry", "nutrition")).to include("calories" => 139, "salt" => 0.6)
      combo.update!(nutrition_source: { "configurable" => true })
      post diary, params: data, as: :json
      expect(response).to have_http_status(:bad_request)
    end

    it "rejects forged components, duplicates, empty meals and incompatible units" do
      sign_in_as(user)
      other = create(:item)
      [ {}, { menu_components: parts * 9 }, { menu_components: parts * 2 }, { menu_components: [ { item_id: other.id, grams: 5 } ] },
        { menu_components: [ { item_id: burger.id, grams: 5 } ] }, { menu_components: [ { item_id: burger.id } ] },
        { menu_components: [ { item_id: burger.id, portions: 0 } ] }, { item_id: burger.id, menu_components: parts } ].each do |data|
        post diary, params: { item_id: combo.id, portions: 1, eaten_on: day }.merge(data), as: :json
        expect(response).to have_http_status(:bad_request)
      end
      expect(user.food_log_entries).to be_empty
    end
  end

  it "rejects ambiguous amounts and prevents use as a weighed product" do
    get "#{catalog}/#{create(:item).id}/nutrition", params: { millilitres: 100 }
    expect(response).to have_http_status(:bad_request)
    get "#{catalog}/#{burger.id}/nutrition", params: { grams: 100 }
    expect(response).to have_http_status(:bad_request)
    sign_in_as(user)
    [ { grams: 100 }, { portions: 0 }, { portions: 1, grams: 20 }, { portions: 1.001 },
      { item_id: create(:item).id, portions: 2 } ].each do |params|
      post diary, params: { item_id: burger.id, eaten_on: day }.merge(params), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(user.food_log_entries).to be_empty
    recipe = create(:recipe, user: user)
    post api_v1_user_recipe_recipe_items_path(user, recipe), params: { item_id: burger.id, grams: 10 }, as: :json
    expect(response).to have_http_status(:bad_request)
    expect { Nutrition::BatchIngredient.extras({ burger.id => burger.ingredient_version }, []) }.to raise_error(Nutrition::RecipeBatch::Changed)
  end
end
