require "rails_helper"

RSpec.describe Nutrition::DiaryRepair do
  let(:blank) { Item::NUTRIENTS.index_with(nil) }
  let(:food) { create(:item, **blank) }
  let(:user) { create(:user, nutrition_goals: { calories: 2000 }) }
  let(:day) { Date.new(2026, 12, 30) }
  let(:entry) { create(:food_log_entry, user: user, item: food, grams: 125, eaten_on: day, meal: "lunch") }

  it "fills only unknowns, including measured zeros, for every affected user and then freezes them" do
    entry
    other = create(:food_log_entry, item: food, grams: 50)
    expect(DiaryNutritionGap.entries_for(food.id).ids).to match_array([ entry.id, other.id ])
    food.update!(calories_per_100g: 200, fat_per_100g: 0)
    expect(entry.reload.nutrition).to include("calories" => 250, "fat" => 0, "salt" => nil)
    expect(other.reload.nutrition["calories"]).to eq(100)
    expect(entry.nutrition_snapshot["recovered_nutrients"]).to match_array(%w[calories fat])
    food.update!(protein_per_100g: 5, salt_per_100g: 0.1, carbohydrate_per_100g: 45)
    expect(DiaryNutritionGap.entries_for(food.id)).to be_empty
    food.update!(calories_per_100g: 300, fat_per_100g: 10, protein_per_100g: nil)
    expect(entry.reload.nutrition).to include("calories" => 250, "fat" => 0, "protein" => 6.25)
    expect(entry.nutrition_snapshot["recovered_nutrients"]).to match_array(Nutrition::Calculate::NUTRIENTS)
    expect(entry).to have_attributes(meal: "lunch", eaten_on: day, grams: 125)
    daily = Users::Nutrition::Daily.for(user: user, date: day)
    expect(daily[:unknown_entries]).to eq(0)
    expect(daily.dig(:nutrition, "calories", :remaining)).to eq(1750)
    summary = Users::Nutrition::Summary.for(days: Users::Nutrition::Report.for(user: user, dates: [ day ]))
    expect(summary.dig(:daily_averages, "protein")).to eq(6.25)
    expect(Users::Export.for(user: user)[:food_log_entries].sole[:nutrition_snapshot]).to eq(entry.nutrition_snapshot)
  end

  it "never overwrites zero or combines a conflicting panel with a partial label" do
    food.update!(salt_per_100g: 0)
    original = entry.nutrition_snapshot.deep_dup
    food.update!(calories_per_100g: 300, salt_per_100g: 1)
    expect(entry.reload.nutrition_snapshot).to eq(original)
    food.update!(salt_per_100g: nil)
    expect(entry.reload.nutrition_snapshot).to eq(original)
    food.update!(salt_per_100g: 0)
    expect(entry.reload.nutrition_snapshot["recovered_nutrients"]).to eq([ "calories" ])
  end

  it "does not infer density, use an estimate, or fill from a retired item" do
    entry
    food.update!(calories_per_100ml: 100, package_volume_ml: 500, package_weight_grams: 400)
    expect(entry.reload.nutrition["calories"]).to be_nil
    food.update!(calories_per_100ml: nil, calories_per_100g: 80, nutrition_estimate: { "name" => "similar food" })
    estimate = create(:food_log_entry, item: food)
    expect(entry.reload.nutrition["calories"]).to be_nil
    food.update!(deleted_at: Time.current, nutrition_estimate: nil)
    expect(entry.reload.nutrition["calories"]).to be_nil
    food.update!(deleted_at: nil, protein_per_100g: 1)
    expect(entry.reload.nutrition["calories"]).to eq(100)
    expect(estimate.reload.nutrition["protein"]).to be_nil
  end

  it "previews an old database without writes and indexes remaining labels on apply" do
    entry
    DiaryNutritionGap.delete_all
    food.update!(calories_per_100g: 80)
    before = entry.reload.nutrition_snapshot.deep_dup
    expected = { entries: 1, nutrients: 1, pending_labels: 1 }
    expect(described_class.run).to eq(expected)
    expect(entry.reload.nutrition_snapshot).to eq(before)
    expect(DiaryNutritionGap.count).to eq(0)
    expect(described_class.run(apply: true)).to eq(expected)
    expect(entry.reload.nutrition["calories"]).to eq(100)
    expect(described_class.run(apply: true)).to eq(expected.merge(entries: 0, nutrients: 0))
    food.update!(fat_per_100g: 0)
    expect(entry.reload.nutrition["fat"]).to eq(0)
    entry.destroy!
    expect(DiaryNutritionGap.count).to eq(0)
  end

  it "tracks bulk copies independently and forgets replaced foods" do
    id = Users::FoodLogEntries::Copy.for(user: user, user_id: user.id, id: entry.id, from: nil, to: day + 1, key: "copy").sole
    entry.update!(item: create(:item))
    expect(DiaryNutritionGap.entries_for(food.id).ids).to eq([ id ])
    food.update!(calories_per_100g: 200)
    expect(FoodLogEntry.find(id).nutrition["calories"]).to eq(250)
    expect(entry.reload.nutrition["calories"]).to eq(123.45.to_d * 1.25)
  end

  it "rechecks the catalog when a stale food is logged after its label was updated" do
    stale = Item.find(food.id)
    food.update!(protein_per_100g: 8)
    log = create(:food_log_entry, item: stale, grams: 150)
    expect(log.reload.nutrition["protein"]).to eq(12)
    expect(log.nutrition_snapshot["recovered_nutrients"]).to eq([ "protein" ])
    expect(DiaryNutritionGap.entries_for(food.id).ids).to eq([ log.id ])
  end

  it "ignores rolled-back changes and does not carry missing labels over to different sources" do
    entry
    Item.transaction(requires_new: true) do
      food.update!(calories_per_100g: 200)
      raise ActiveRecord::Rollback
    end
    expect(entry.reload.nutrition["calories"]).to be_nil
    replacement = create(:item, calories_per_100g: nil)
    entry.update!(item: replacement)
    food.reload.update!(calories_per_100g: 400)
    expect(entry.reload.nutrition["calories"]).to be_nil
    replacement.update!(calories_per_100g: 80)
    expect(entry.reload.nutrition["calories"]).to eq(100)
  end

  it "uses the final label even when a catalog transaction also saves unrelated metadata" do
    entry
    Item.transaction(requires_new: true) do
      food.update!(calories_per_100g: 40)
      food.update!(calories_per_100g: 80)
      food.update!(name: "Renamed during import")
      expect(entry.reload.nutrition["calories"]).to be_nil
    end
    expect(entry.reload.nutrition["calories"]).to eq(100)
  end
end
