require "rails_helper"

RSpec.describe "Food and recipe search" do
  let(:viewer) { create(:user) }
  let(:root) { "/api/v1/users/#{viewer.id}" }

  def foods(term, **filters)
    get api_v1_items_path, params: { search: term, **filters }
    expect(response).to have_http_status(:ok)
    json.fetch("items").pluck("id")
  end

  it "matches Lithuanian cases before pagination without widening the pack or the brand" do
    juice = create(:item, name: "CIDO sultys", package_volume_ml: 1500)
    drink = create(:item, name: "Įvairių vaisių sulčių gėrimas CIDO FRUTTO", package_volume_ml: 1500)
    create(:favorite_item, item: drink)
    create(:item, name: "CIDO sultinys", package_volume_ml: 1500)
    create(:item, name: "Obuolių sulčių gėrimas", package_volume_ml: 1500)
    create(:item, :deleted, name: "CIDO su sultimis", package_volume_ml: 1500)
    create_list(:store_item, 2, item: drink, original_name: "Įv. vaisių sulčių gėrimas CIDO FRUTTO")

    expect(foods("sultys cido")).to eq([ juice.id, drink.id ])
    expect(foods("sultys cido", per_page: 1, page: 2)).to eq([ drink.id ])
    expect(json.dig("pagination", "total_entries")).to eq(2)
    expect(foods("SULČIŲ CIDO")).to eq([ drink.id, juice.id ])
    expect(foods("sultys cido frutto 1,5L")).to eq([ drink.id ])
    expect(foods("cido sultys frutto 1500 ml")).to eq([ drink.id ])
    expect(foods("sultys cido 1.5kg")).to be_empty
    expect(foods("sultys cido 1l")).to be_empty
    expect(foods("sultys cido 1,5", category: "bakery")).to be_empty
  end

  it "combines inflections, typos and shop labels while preferring whole words" do
    drink = create(:item, name: "Vaisinis kokteilis")
    create(:store_item, item: drink, original_name: "Obuolių ir kriaušių sulčių gėrimas")
    create(:item, name: "Obuolių sultinys")
    create(:item, name: "Obuolių presulčių")
    expect(foods("obuolys sultys")).to eq([ drink.id ])
    expect(foods("sultys kriause obuoliu")).to eq([ drink.id ])
    expect(foods("obouliu sultys")).to eq([ drink.id ])
    expect(foods("obuolys sul%")).to be_empty

    cheese = create(:item, name: "Sūrio lazdelės PIK-NIK")
    create(:item, name: "Pienas PIK-NIK")
    expect(foods("suris piknik")).to eq([ cheese.id ])
  end

  it "searches inflected recipe names and descriptions only in the requested collection" do
    sign_in_as(viewer)
    mine = create(:recipe, user: viewer, name: "Vištienos ir bulvių sriuba")
    shared = create(:recipe, name: "Troškinys", description: "Su bulvėmis ir vištiena", visibility: "public")
    create(:recipe, name: "Bulvės su vištiena")
    create(:recipe, :deleted, user: viewer, name: "Bulvės ir vištiena")
    viewer.favorite_recipes.create!(recipe: shared)
    get "#{root}/recipes", params: { search: "vistiena bulves" }
    expect(json.fetch("recipes").pluck("id")).to eq([ mine.id ])
    get "#{root}/favorite_recipes", params: { search: "vištienos bulvių" }
    expect(json.fetch("favorite_recipes").sole.dig("recipe", "id")).to eq(shared.id)
    get "/api/v1/public_recipes", params: { search: "bulves vistienos" }
    expect(json.fetch("recipes").pluck("id")).to eq([ shared.id ])
  end

  it "finds split brands before longer prefixes, regardless of favorites, shop duplicates or page" do
    bread = create(:item, name: "Pikniko duonelės su sūriu", category: "bakery")
    create(:favorite_item, item: bread)
    cheese = create(:item, name: "Plėšomas sūris PIK-NIK", category: "dairy")
    create_list(:store_item, 2, item: cheese, original_name: "PIK NIK sūris")
    other = create(:item, name: "Lazdelės PIK NIK", category: "dairy")
    create(:item, :deleted, name: "PIKNIK")

    [ "piknik", "Pik Nik", "pik-nik", "pik–nik" ].each do |term|
      expect(foods(term)).to eq([ other.id, cheese.id, bread.id ])
    end
    expect(foods("piknik", per_page: 1, page: 2)).to eq([ cheese.id ])
    expect(json["pagination"]).to include("total_entries" => 3, "total_pages" => 3)
    expect(foods("piknik suris", category: "dairy")).to eq([ cheese.id ])
    [ "piknki", "pinkik" ].each do |typo|
      expect(foods(typo)).to contain_exactly(cheese.id, other.id)
    end
  end

  it "keeps literal matches, then includes near matches from names and store labels" do
    exact = create(:item, name: "Varške")
    whole = create(:item, name: "Liesa varškė")
    partial = create(:item, name: "Varškės pyragas")
    typo = create(:item, name: "Varkše")
    alias_only = create(:item, name: "Cheese")
    create(:store_item, item: alias_only, original_name: "Varšle")
    create(:item, name: "Vaisiai")
    expect(foods("varske")).to eq([ exact.id, whole.id, partial.id, typo.id, alias_only.id ])
    expect(foods("VARS\u030CKE\u0307")).to eq([ exact.id, whole.id, partial.id, typo.id, alias_only.id ])
    expect(foods("pyragas varskes")).to eq([ partial.id ])
  end

  it "tolerates misspellings in the name while enforcing the pack, including comma decimals" do
    drink = create(:item, name: "Coca-Cola", package_volume_ml: 1500)
    powder = create(:item, name: "Cola powder", package_weight_grams: 1500)
    create(:item, name: "Cola 15000 ml", package_volume_ml: 15_000)
    create(:item, name: "Cola 11.5 L", package_volume_ml: 11_500)
    create(:item, name: "Cola mini", package_volume_ml: 150)
    [ "cloa 1500", "cloa 1.5", "cloa 1,5" ].each do |query|
      expect(foods(query)).to contain_exactly(drink.id, powder.id)
    end
    [ "cloa 1.5L", "1500 ml cloa", "cloa 1,5 l" ].each do |query|
      expect(foods(query)).to eq([ drink.id ])
    end
    expect(foods("cloa 1500g")).to eq([ powder.id ])
    expect(foods("cloa 1501")).to be_empty
  end

  it "distinguishes a single pack from a size printed on a multipack" do
    bottle = create(:item, name: "Cola", package_volume_ml: 1500)
    pack = create(:item, name: "Cola 4 x 1,5 L", package_volume_ml: 6000)
    expect(foods("cloa 1.5")).to contain_exactly(bottle.id, pack.id)
    expect(foods("cloa 1.5L")).to eq([ bottle.id ])
    expect(foods("cloa 6L")).to eq([ pack.id ])
  end

  it "uses literal short terms and skips fuzzy matching for barcodes and punctuation" do
    food = create(:item, name: "Kefyras 3%", barcode: "4006381333931")
    create(:item, name: "Other 30", barcode: "4006381333948")
    expect(foods("3%")).to eq([ food.id ])
    expect(foods("4006381333931")).to eq([ food.id ])
    expect(foods("4006381333955")).to be_empty
    expect(foods("kefyras_")).to be_empty
    expect(foods("šis")).to be_empty
  end

  it "filters recipes by visible names and descriptions in all three collections" do
    sign_in_as(viewer)
    mine = create(:recipe, user: viewer, name: "Varškės apkepas", category: "breakfast")
    public_recipe = create(:recipe, name: "Dessert", description: "Šiltas apkepas", visibility: "public", category: "dessert")
    create(:recipe, name: "Apkepas")
    create(:recipe, :deleted, user: viewer, name: "Apkepas")
    create(:recipe, name: "Apkepas su medumi", visibility: "public")
    viewer.favorite_recipes.create!(recipe: mine)
    viewer.favorite_recipes.create!(recipe: public_recipe)

    get "#{root}/recipes", params: { search: "apkpeas" }
    expect(json["recipes"].pluck("id")).to eq([ mine.id ])
    get "#{root}/favorite_recipes", params: { search: "apkpeas", per_page: 1 }
    expect(json["favorite_recipes"].sole.dig("recipe", "id")).to eq(mine.id)
    expect(json.dig("pagination", "total_entries")).to eq(2)
    get "#{root}/favorite_recipes", params: { search: "apkpeas", category: "dessert" }
    expect(json["favorite_recipes"].sole.dig("recipe", "id")).to eq(public_recipe.id)
    expect(json["available_categories"]).to contain_exactly("breakfast", "dessert")
    get "/api/v1/public_recipes", params: { search: "siltas apkpeas" }
    expect(json["recipes"].pluck("id")).to eq([ public_recipe.id ])
    get "#{root}/recipes", params: { search: "z" * 256 }
    expect(json["recipes"]).to be_empty
  end

  it "ranks public names over popular partial matches and still applies other filters" do
    exact = create(:recipe, visibility: "public", name: "Piknik", category: "snack")
    split = create(:recipe, visibility: "public", name: "PIK-NIK lazdelės", category: "snack")
    partial = create(:recipe, visibility: "public", name: "Pikniko salotos", category: "salad")
    viewer.favorite_recipes.create!(recipe: partial)
    ingredient = create(:recipe_item, recipe: split)
    get "/api/v1/public_recipes", params: { search: "piknik" }
    expect(json["recipes"].pluck("id")).to eq([ exact.id, split.id, partial.id ])
    get "/api/v1/public_recipes", params: { search: "piknik", item_ids: ingredient.item_id.to_s, category: "snack" }
    expect(json["recipes"].pluck("id")).to eq([ split.id ])
  end
end
