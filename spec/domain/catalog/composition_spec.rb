require "rails_helper"

RSpec.describe Catalog::Composition do
  let(:food) { create(:item, name: "Bananai, 1 kg", **Item::NUTRIENTS.index_with(nil)) }
  let(:listing) { create(:store_item, item: food, original_name: "BANANAS, 1 vnt.") }
  let(:admin) { create(:user, admin: true) }

  before { listing }

  it "previews and queues once, requires review and attributes the approved panel" do
    expect(described_class.suggest.sole[:outcome]).to eq("review")
    expect(NutritionMatch.count).to be_zero
    described_class.suggest(apply: true)
    expect(described_class.suggest(apply: true).sole[:outcome]).to eq("unchanged")
    review = Catalog::MatchReview.new(NutritionMatch.pending.sole)
    expect(review.details).to include(reason: "generic_estimate", can_accept: true)
    expect { review.decide!("accept", create(:user)) }.to raise_error(Users::Errors::AccessDenied)
    expect(food.reload.calories_per_100g).to be_nil
    review.decide!("accept", admin)
    source = { "name" => "Banana, raw (06.525)", "url" => "https://www.matvaretabellen.no/en/banana-raw/" }
    expect(Items::Serialize.for(item: food.reload)).to include(nutrition_estimate: source, calories_per_100g: 88)
    expect(described_class.suggest).to be_empty
    expect(Catalog::OtherPack.compatible?(Item.new, food)).to be(false)
    entry = create(:food_log_entry, item: food)
    recipe = create(:recipe, user: admin)
    create(:recipe_item, recipe: recipe, item: food)
    other = create(:recipe_item, recipe: recipe)
    meal = create(:food_log_entry, item: nil, recipe: recipe, user: admin)
    expect(meal.nutrition_snapshot["estimated"]).to be(true)
    batch = Nutrition::RecipeBatch.new(meal.nutrition_snapshot.fetch("batch"))
    edited = batch.adjusted(version: batch.details[:version], amounts: { food.id => 0, other.item_id => 50 })
    meal.store_nutrition(edited.basis, edited)
    expect(meal.nutrition_snapshot).not_to have_key("estimated")
    food.update!(Item::NUTRIENTS.index_with(nil))
    expect(food.reload.nutrition_estimate).to be_nil
    expect(Users::FoodLogEntries::Serialize.for(entry: entry.reload)).to include(estimated: true)
  end

  it "rejects branded, processed, barcoded, volume and partially labelled foods" do
    [ "Bananai BON VIA", "Džiovinti bananai", "Bananai, 1 kg / 300 g" ].each do |name|
      expect(described_class.lookup(Item.new(name: name))).to be_nil
    end
    expect(described_class.lookup(Item.new(name: "Bananai", barcode: "96385074"))).to be_nil
    expect(described_class.lookup(Item.new(name: "Bananai", package_volume_ml: 100))).to be_nil
    expect(described_class.lookup(Item.new(name: "Bananai", salt_per_100g: 0))).to be_nil
    listing.update!(barcode: "96385074")
    expect(described_class.suggest).to be_empty
  end

  it "rechecks all shop names at acceptance and respects dismissal" do
    described_class.suggest(apply: true)
    review = Catalog::MatchReview.new(NutritionMatch.pending.sole)
    listing.update!(original_name: "Bananai BON VIA")
    expect(review.details[:can_accept]).to be(false)
    expect { review.decide!("accept", admin) }.to raise_error(Catalog::MatchReview::Changed)
    review.decide!("dismiss", admin)
    listing.update!(original_name: "Bananai")
    expect(described_class.suggest(apply: true).sole[:outcome]).to eq("unchanged")
    expect(NutritionMatch.pending).to be_empty
  end
end
