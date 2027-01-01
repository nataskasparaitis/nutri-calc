require "rails_helper"

RSpec.describe "Volume serving sizes" do
  let(:admin) { create(:user, :admin) }
  let(:user) { create(:user) }
  let(:logs) { api_v1_user_food_log_entries_path(user) }
  let(:items) { "/api/v1/items" }
  let(:label) { { name: "Sample drink", calories_per_100ml: 200, package_volume_ml: 750 } }
  let(:sizes) { [ { name: "Shot", millilitres: 25 }, { name: "Glass", millilitres: 125.5 } ] }
  let(:drink) { Item.create!(**label, serving_name: "Shot", serving_millilitres: 25) }
  let(:day) { "2027-01-01" }

  it "saves multiple sizes, logs a fractional count and freezes the ml sizes through changes and copies" do
    sign_in_as(admin)
    post items, params: label.merge(serving_sizes: sizes), as: :json
    expect(response).to have_http_status(:created)
    food = json.fetch("item")
    expect(food).to include("serving_millilitres" => 25, "serving_sizes" => sizes.as_json)
    expect(food).not_to have_key("serving_grams")
    sign_in_as(user)
    post logs, params: { item_id: food["id"], servings: 1.5, serving_name: "Shot", eaten_on: day }, as: :json
    log = json.fetch("food_log_entry")
    expect(log).to include("millilitres" => 37.5)
    expect(log).not_to have_key("grams")
    expect(log.dig("nutrition", "calories")).to eq(75)
    expect(log["measure"]).to include("servings" => 1.5, "serving_name" => "Shot", "serving_millilitres" => 25)
    target = "#{logs}/#{log.fetch("id")}"
    Item.find(food.fetch("id")).update!(serving_millilitres: 35, calories_per_100ml: 300)
    patch target, params: { serving_name: "Glass", servings: 2 }, as: :json
    expect(json.dig("food_log_entry", "millilitres")).to eq(251)
    expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(502)
    patch target, params: { serving_name: "Shot", servings: 2 }, as: :json
    expect(json.dig("food_log_entry", "millilitres")).to eq(50)
    post "#{target}/duplicate", params: { to: "2027-01-02" }, headers: { "Idempotency-Key" => "ml" }, as: :json
    copy = user.food_log_entries.find(json.fetch("entry_ids").sole)
    expect(copy.nutrition_snapshot.dig("measure", "servings")).to eq(2)
    expect(copy.nutrition["calories"]).to eq(100)
    patch target, params: { millilitres: 50 }, as: :json
    expect(json.dig("food_log_entry", "measure")).not_to have_key("servings")
  end

  it "lets an admin define a single size, and rejects mismatched or ambiguous units" do
    sign_in_as(admin)
    target = "#{items}/#{drink.id}"
    patch target, params: { serving_name: "Cup", serving_millilitres: 125.5 }, as: :json
    expect(json["item"]).to include("serving_name" => "Cup", "serving_millilitres" => 125.5)
    [
      { serving_sizes: [ sizes.first, { name: "Cup", grams: 125 } ] },
      { serving_sizes: [ sizes.first.merge(grams: 20) ] },
      { serving_name: "Shot", serving_grams: 25, serving_millilitres: 25 },
      { serving_sizes: [ { name: "Shot", millilitres: 10.001 } ] }
    ].each do |attrs|
      patch target, params: attrs, as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(drink.reload.serving_millilitres).to eq(125.5)
    patch target, params: { serving_name: nil, serving_millilitres: nil }, as: :json
    expect(drink.reload.serving_attributes).to be_empty
    patch "#{items}/#{create(:item).id}", params: { serving_sizes: sizes }, as: :json
    expect(response).to have_http_status(:bad_request)
  end

  it "keeps secondary measures on a primary edit but never reinterprets them in another unit" do
    sign_in_as(admin)
    target = "#{items}/#{drink.id}"
    patch target, params: { serving_sizes: sizes }, as: :json
    patch target, params: { serving_name: "Shot", serving_millilitres: 30 }, as: :json
    expect(json["item"]["serving_sizes"]).to eq([ { "name" => "Shot", "millilitres" => 30 }, sizes.last.as_json ])
    patch target, params: { serving_name: "Scoop", serving_grams: 20 }, as: :json
    expect(drink.reload.serving_sizes).to eq([ { "name" => "Scoop", "grams" => 20 } ])
  end

  it "keeps recipe ingredients, their adjustments and extras in ml even with no conversion to grams" do
    sign_in_as(user)
    recipe = create(:recipe, user: user)
    path = api_v1_user_recipe_recipe_items_path(user, recipe)
    shot = { item_id: drink.id, serving_name: "Shot", serving_millilitres: 25, servings: 2 }
    [ shot.merge(serving_grams: 25), shot.merge(serving_millilitres: 30),
      shot.except(:serving_millilitres).merge(serving_grams: 25) ].each do |attrs|
      post path, params: attrs, as: :json
      expect(response).to have_http_status(:bad_request)
    end
    post path, params: shot, as: :json
    expect(json.fetch("recipe_item")).to include("millilitres" => 50, "measure" => shot.except(:item_id).as_json)
    drink.update!(serving_millilitres: 30)
    batch = Nutrition::RecipeBatch.capture(recipe.reload)
    expect(batch.weight).to be_nil
    expect(batch.basis[:totals]["calories"]).to eq(100)
    extra = Item.create!(**label.merge(name: "Mixer"), serving_name: "Glass", serving_millilitres: 150)
    post logs, params: { recipe_id: recipe.id, batch_fraction: 0.5, eaten_on: day, batch_version: batch.details[:version],
      extra_ingredients: { extra.id => extra.ingredient_version },
      ingredient_servings: { drink.id => { serving_name: "Shot", servings: 3 },
        extra.id => { serving_name: "Glass", servings: 1 } } }, as: :json
    log = json.fetch("food_log_entry")
    expect(log.dig("batch", "ingredients").pluck("millilitres")).to eq([ 75, 150 ])
    expect(log.dig("nutrition", "calories")).to eq(225)
    expect(recipe.recipe_items.sole.millilitres).to eq(50)
  end

  it "rejects counts that cannot be recorded exactly in millilitres" do
    sign_in_as(user)
    drink.update!(serving_millilitres: 1.01)
    post logs, params: { item_id: drink.id, eaten_on: day, servings: 0.5 }, as: :json
    expect(response).to have_http_status(:bad_request)
    expect(user.food_log_entries).to be_empty
  end
end
