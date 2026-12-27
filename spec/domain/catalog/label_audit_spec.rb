require "rails_helper"
require "tempfile"
require "rake"

RSpec.describe Catalog::LabelAudit do
  let!(:food) do
    create(:item, **Item::NUTRIENTS.index_with(nil), barcode: "96385074", name: "Pepper sauce, 85 ml", package_volume_ml: 85,
      calories_per_100ml: 19, fat_per_100ml: 0.5, carbohydrate_per_100ml: 2.5, protein_per_100ml: 0.6, salt_per_100ml: 10)
  end

  def report(audit = described_class.new)
    rows = {}
    audit.each { |item, row| rows[item.id] = row }
    rows
  end

  it "distinguishes a complete but unconvertible label from missing and contradictory measurements" do
    ok = create(:item, name: "Milk, 1 l", package_volume_ml: 1000)
    odd = create(:item, name: "Cream, 150 ml / 85 g", package_volume_ml: 85)
    no_label = create(:item, **Item::NUTRIENTS.index_with(nil), package_volume_ml: 330)
    create(:store_item, item: no_label, original_name: "Drink, 10g. proteino, 330ml")
    create(:item, :deleted)
    expect(report[odd.id][:issues]).to eq([ "check_pack" ])
    expect(report[food.id]).to include(unit: "ml", issues: [ "missing_conversion" ], evidence: [])
    expect(report[no_label.id]).to include(unit: nil, issues: [ "incomplete" ])
    expect(report).not_to have_key(ok.id)
    food.update!(package_weight_grams: 100)
    expect(report).not_to have_key(food.id)
  end

  it "compares compatible GTIN and pack evidence across units, with no catalog writes" do
    maker = { item_id: food.id, name: "Pepper sauce", quantity: "85 ml", url: "https://example.com/sauce",
      gtin8: food.barcode, nutrition: { "servingSize" => "100 g", "calories" => "18 kcal" } }
    product = { code: food.barcode, quantity: "85 ml", nutrition_data_per: "100g", nutriments: { "energy-kcal_100g" => 18 } }
    Tempfile.create do |m|
      Tempfile.create do |off|
        m.puts("bad json", "[]", maker.to_json, maker.merge(name: "Other").to_json)
        off.puts(product.to_json, product.merge(quantity: "95 ml").to_json)
        m.flush
        off.flush
        sources = Catalog::LabelSources.new(manufacturers: m.path, facts: off.path)
        row = report(described_class.new(sources: sources))[food.id]
        expect(row[:issues]).to contain_exactly("different_units", "missing_conversion")
        expect(row[:evidence].pluck(:source)).to contain_exactly("manufacturer", "Open Food Facts (ODbL)")
        expect(food.reload.calories_per_100ml).to eq(19)
        expect(NutritionMatch.count).to eq(0)
      end
    end
  end

  it "streams the read-only task for all foods or a single food" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:audit_labels")
    task = Rake::Task["catalog:audit_labels"]
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("ITEM_ID").and_return(nil)
    expect { task.execute }.to output(/missing_conversion/).to_stdout
    allow(ENV).to receive(:[]).with("ITEM_ID").and_return("0")
    expect { task.execute }.to output("").to_stdout
  end

  it "requires a matching listing and respects shop rate limits" do
    listing = create(:store_item, item: food)
    sources = Catalog::LabelSources.new(shops: true)
    reader = instance_double(Catalog::Reader)
    verifier = instance_double(Retail::Refresh)
    allow(Catalog::Reader).to receive(:new).and_return(reader)
    allow(Retail::Refresh).to receive(:new).and_return(verifier)
    allow(verifier).to receive(:compatible?).and_return(false, true, true)
    allow(reader).to receive(:read).and_return(nil, {}, {}, { name: food.name, calories_per_100ml: 17 })
    3.times { expect(sources.for(food)).to be_empty }
    expect(report(described_class.new(sources: sources))[food.id][:issues]).to include("different_values")
    allow(reader).to receive(:read).and_return(name: food.name, unverified_label: { "calories" => 18 })
    row = report(described_class.new(sources: sources))[food.id]
    expect(row[:issues]).to include("unknown_unit")
    expect(row[:issues]).not_to include("different_units")
    expect(Catalog::LabelReview.new(apply: true).call(food, row)).to eq([ "check_manually" ])
    allow(reader).to receive(:read).and_raise(Retail::Client::Missing)
    expect(sources.for(food)).to be_empty
    allow(reader).to receive(:read).and_raise(Retail::Client::Blocked)
    expect { sources.for(food) }.to raise_error(Retail::Client::Blocked)
    listing.store.update!(source: "lidl")
    expect(sources.for(food.reload)).to be_empty
  end
end
