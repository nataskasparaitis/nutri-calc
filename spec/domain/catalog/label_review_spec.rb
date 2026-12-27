require "rails_helper"
require "tempfile"
require "rake"

RSpec.describe Catalog::LabelReview do
  let(:admin) { create(:user, admin: true) }
  let(:food) { create(:item, name: "Pepper sauce", package_volume_ml: 85, barcode: "96385074").reload }
  let(:panel) { Item::VOLUME_NUTRIENTS.zip([ 19, 0.5, 2.5, 0.6, 10 ]).to_h }
  let(:label) { { source: "manufacturer", url: "https://maker.test/sauce", name: food.name, barcode: "96385074", nutrients: panel } }
  let(:runner) { described_class.new(trusted_hosts: [ "maker.test" ], apply: true) }
  let(:report) { { evidence: [ label ], issues: [] } }
  let(:snapshot) { CatalogSnapshot.capture!(create(:store_item, item: food)) }

  it "applies only the unedited imported panel from an explicitly trusted producer, keeping the pack" do
    snapshot
    expect(described_class.new(trusted_hosts: [ "maker.test" ]).call(food, report)).to eq([ "would_apply" ])
    expect(NutritionMatch.count).to eq(0)
    expect(runner.call(food, report)).to eq([ "applied" ])
    expect(food.reload).to have_attributes(package_volume_ml: 85, calories_per_100g: nil, calories_per_100ml: 19)
    expect(food.nutrition_source).to include("unit" => "ml", "status" => "verified")
    expect(NutritionMatch.last.state).to eq("filled")
    expect(runner.call(food, report)).to eq([ "unchanged" ])
    expect(runner.call(food, report.merge(evidence: [ label.merge(nutrients: Item::NUTRIENTS.index_with(1)) ])))
      .to eq([ "queued" ])
    Catalog::MatchReview.new(NutritionMatch.last).decide!("accept", admin)
    expect(food.reload.nutrition_source["unit"]).to eq("g")
    Items::Update.for(user: admin, id: food.id,
      attributes: Item::NUTRIENTS.index_with(nil).merge(panel))
    expect(food.reload.nutrition_source).to include("unit" => "ml", "status" => "manual")
  end

  it "defers untrusted, conflicting, suspicious, manually maintained or stale evidence" do
    expect(runner.call(food, report)).to eq([ "queued" ])
    snapshot
    expect(runner.call(food, report.merge(issues: [ "check_pack" ]))).to eq([ "recorded" ])
    expect(described_class.new.call(food, report)).to eq([ "would_queue" ])
    other = label.merge(nutrients: panel.merge(fat_per_100ml: 2), source: "photo")
    expect(runner.call(food, report.merge(evidence: [ label, other ]))).to eq(%w[recorded queued])
    expect(food.reload.calories_per_100ml).to be_nil
    fresh = Item.find(food.id)
    food.update!(name: "New sauce")
    expect(runner.call(fresh, report)).to eq([ "stale" ])
    Items::Update.for(user: admin, id: food.id, attributes: { salt_per_100g: 1 })
    expect(food.reload.nutrition_source).to include("status" => "manual")
    expect(runner.call(food, report)).to eq([ "queued" ])
  end

  it "blocks invalid or incomplete panels, conflicting barcodes and reassignment" do
    invalid = [ panel.except(:salt_per_100ml), panel.merge(salt_per_100ml: -1), panel.merge(protein_per_100ml: 100),
      panel.merge(fat_per_100ml: "2"), panel.merge(salt_per_100ml: 0.001), panel.merge(calories_per_100ml: 1000) ]
    invalid.each do |nutrients|
      expect(runner.call(food, report.merge(evidence: [ label.merge(nutrients: nutrients) ]))).to eq([ "check_manually" ])
    end
    food.update!(barcode: nil)
    create(:item, barcode: "96385074")
    expect(runner.call(food, report)).to eq([ "check_manually" ])
    food.update!(name: "Peppers")
    expect(runner.call(food, report.merge(evidence: [ label.merge(barcode: "0") ]))).to eq([ "check_manually" ])
  end

  it "checks a recovered barcode independently, remembering a dismissal" do
    food.update!(barcode: nil)
    photo = label.merge(source: "photo", nutrients: {})
    data = report.merge(evidence: [ photo ])
    expect(runner.call(food, data)).to eq([ "queued" ])
    match = NutritionMatch.last
    review = Catalog::MatchReview.new(match)
    expect(review.details).to include(can_accept: true, suggested_barcode: "96385074", proposed: {})
    review.decide!("dismiss", admin)
    expect(runner.call(food, data)).to eq([ "recorded" ])
    expect(runner.call(food, report)).to eq([ "queued" ])
    match = NutritionMatch.last
    review = Catalog::MatchReview.new(match)
    expect(review.details).to include(unit: "g", source_unit: "ml")
    review.decide!("accept", admin)
    expect(food.reload).to have_attributes(calories_per_100g: nil, barcode: "96385074", salt_per_100ml: 10)
    expect(match.reload.reviewer).to eq(admin)
  end

  it "preserves nutrition for barcode-only changes and catches a concurrent duplicate" do
    food.update!(barcode: nil)
    match = NutritionMatch.new(proposed: { barcode: "96385074" })
    correction = Catalog::LabelCorrection.new(match)
    correction.apply!(food)
    expect(food.reload.nutrition_source).to be_nil
    expect(correction.compatible?(food)).to be(false)
    expect { correction.apply!(create(:item)) }.to raise_error(Catalog::MatchReview::Changed)
  end

  it "accepts only well-formed scans for the same food, image and pack and defaults to preview" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:review_labels")
    task = Rake::Task["catalog:review_labels"]
    scan = { item_id: food.id, name: food.name, pack: food.package_attributes, barcode: food.barcode,
      nutrients: panel, status: "unverified" }
    Tempfile.create do |file|
      file.puts("bad json", "[]")
      [ { name: "Other" }, { pack: {} }, { image_url: "http://local" }, { image_url: "https://example.org/other" },
        { barcode: "0" }, { barcode: "7311310038809" }, { nutrients: { active: 1 } }, {} ].each do |attrs|
        file.puts(scan.merge(attrs).to_json)
      end
      file.flush
      create(:item, salt_per_100g: nil)
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("PHOTO_RESULTS").and_return(file.path)
      expect { task.execute }.to output(/"decisions":\["would_queue"\]/).to_stdout
      expect(NutritionMatch.count).to eq(0)
      allow(ENV).to receive(:[]).with("ITEM_ID").and_return(food.id.to_s)
      allow(ENV).to receive(:[]).with("APPLY").and_return("1")
      expect { task.execute }.to output(/"queued"/).to_stdout
      expect(NutritionMatch.count).to eq(1)
      expect(food.reload.calories_per_100ml).to be_nil
    end
  end
end
