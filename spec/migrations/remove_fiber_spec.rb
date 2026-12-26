# frozen_string_literal: true

require "rails_helper"
require_relative "../../db/migrate/20261226071500_remove_fiber"

RSpec.describe RemoveFiber do
  def migrate_history
    ActiveRecord::Migration.suppress_messages { described_class.new.clean_history }
  end

  it "keeps original meal and ingredient values, including zeroes, after a catalog edit" do
    recipe = create(:recipe)
    recipe.user.update!(nutrition_goals: { fiber: 20, salt: 0 })
    item = create(:item)
    create(:recipe_item, recipe: recipe, item: item, grams: 100)
    entry = create(:food_log_entry, :for_recipe, recipe: recipe, user: recipe.user, grams: 100)
    original = entry.reload.nutrition_snapshot.deep_dup
    snapshot = entry.nutrition_snapshot
    snapshot["totals"]["fiber"] = nil
    snapshot["batch"]["ingredients"].first["per_100g"]["fiber"] = "2"
    entry.update!(nutrition_snapshot: snapshot)
    item.update!(calories_per_100g: 250)

    migrate_history
    expect(recipe.user.reload.nutrition_goals).to eq("salt" => 0)
    expect(entry.reload.nutrition_snapshot).to eq(original)
    expect(entry.nutrition).to include("calories" => 123.45.to_d, "fat" => 0)
    expect(entry.nutrition.values).not_to include(nil)
  end

  it "retains decisions, drops redundant suggestions and keeps unrelated matches actionable" do
    item = create(:item, protein_per_100g: nil)
    baseline = NutritionMatch.baseline_for(item)
    old = baseline.merge("fiber_per_100g" => nil, "fiber_per_100ml" => nil)
    attributes = { item: item, source: "rimi", source_url: product_url, source_name: item.name,
      reason: "similar_product", baseline: old, state: "pending" }
    panel = { "protein_per_100g" => 4 }
    dismissed = NutritionMatch.new(**attributes, proposed: panel, state: "dismissed")
    dismissed.record!
    redundant = NutritionMatch.new(**attributes, proposed: panel.merge("fiber_per_100g" => 1))
    redundant.record!
    obsolete = NutritionMatch.new(**attributes, proposed: { "fiber_per_100g" => 3, "fat_per_100g" => 0 })
    obsolete.record!
    pending = NutritionMatch.new(**attributes, proposed: { "protein_per_100g" => 0, "fiber_per_100g" => 2 })
    pending.record!

    2.times { migrate_history }
    expect(dismissed.reload.state).to eq("dismissed")
    expect(NutritionMatch.new(**attributes, baseline: baseline, proposed: panel).record!).to be(false)
    expect([ redundant.reload.state, obsolete.reload.state ]).to eq(%w[superseded superseded])
    expect(NutritionMatch.pending.sole).to eq(pending)
    expect(pending.reload.additions).to eq("protein_per_100g" => 0)
    Catalog::MatchReview.new(pending).decide!("accept", create(:user, :admin))
    expect(item.reload.protein_per_100g).to eq(0)
  end

  it "preserves import previews and product names that mention fiber" do
    store = Store.find_or_create_by!(source: "rimi", area: "")
    batch = RetailImport.create!(store: store, user: create(:user, :admin), url: product_url, max_products: 1)
    row = batch.import_rows.create!(url: product_url,
      proposal: { name: "High fiber", fiber_per_100ml: 4, salt_per_100ml: 0 },
      evidence: { candidates: [ { agree: %w[salt_per_100ml fiber_per_100ml], differ: %w[fiber_per_100g] } ] })
    migrate_history
    expect(row.reload.proposal).to eq("name" => "High fiber", "salt_per_100ml" => 0)
    expect(row.evidence["candidates"].sole).to eq("agree" => [ "salt_per_100ml" ], "differ" => [])
  end
end
