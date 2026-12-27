require "rails_helper"
require "rake"
require "tempfile"

RSpec.describe Catalog::ManufacturerLabel do
  let(:food) { create(:item, name: "Rye bread 500 g", package_weight_grams: 500, salt_per_100g: nil) }
  let(:row) do
    { "item_id" => food.id, "name" => "Rye bread", "url" => "https://bakery.example/rye",
      "quantity" => "0.5 kg", "gtin13" => "4006381333931",
      "nutrition" => { "servingSize" => "100 g", "calories" => "237 kcal", "saltContent" => "0,6 g",
        "proteinContent" => "4 mg" } }
  end

  it "previews local evidence and queues traceable labels without changing foods" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:manufacturer_labels")
    Tempfile.create("labels") do |file|
      file.puts("bad json", "[]", row.to_json, row.merge("url" => "http://example.test/").to_json,
        row.merge("item_id" => -1).to_json, row.merge("name" => "Wrong product").to_json)
      file.flush
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("LABEL_FILE").and_return(file.path)
      expect { Rake::Task["catalog:manufacturer_labels"].execute }.to output(/"review": 1/).to_stdout
      expect(NutritionMatch.count).to eq(0)
      expect(Catalog::EvidenceFile.read(file.path, provider: described_class, apply: true))
        .to eq("skipped" => 4, "invalid_json" => 1, "review" => 1)
      match = NutritionMatch.pending.sole
      expect(match).to have_attributes(source_url: row["url"], reason: "manufacturer_label")
      expect(match.additions).to eq("salt_per_100g" => 0.6)
      expect(food.reload.salt_per_100g).to be_nil
    end
  end

  it "recognizes explicit metadata only, rejects incompatible evidence and preserves zero" do
    expect(Retail::ProductBarcode.read("sku" => "4006381333931")).to be_nil
    expect(Retail::ProductBarcode.read("ean" => "96385074")).to eq("96385074")
    expect(Retail::ProductBarcode.read("barcode" => "96385074", "gtin" => "4006381333931")).to be_nil
    expect(described_class.read(food, row.merge("quantity" => "2 kg"))).to be_nil
    expect(described_class.read(food, row.except("quantity"))).to be_nil
    expect(described_class.read(food, row.except("name"))).to be_nil
    expect(described_class.read(food, row.merge("nutrition" => {}))).to be_nil
    expect(described_class.read(food, row.merge("gtin13" => "111"))).to be_nil
    food.update!(barcode: "96385074")
    expect(described_class.read(food.reload, row)).to be_nil
    food.update!(barcode: nil)
    create(:item, barcode: row["gtin13"])
    expect(described_class.read(food.reload, row)).to be_nil
    juice = Item.new(name: "Orange", package_volume_ml: 500)
    pack = row.except("gtin13").merge("quantity" => "500 ml", "name" => "Orange")
    expect(described_class.read(juice, pack)[:nutrients]).to include(calories_per_100g: 237)
    pack["nutrition"]["servingSize"] = "100 g/ml"
    expect(described_class.read(juice, pack)).to be_nil
    pack["nutrition"].merge!("servingSize" => "100 ml", "saltContent" => "0 g")
    expect(described_class.read(juice, pack)[:nutrients]).to include(salt_per_100ml: 0)
  end
end
