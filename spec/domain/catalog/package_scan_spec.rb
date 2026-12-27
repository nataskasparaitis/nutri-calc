require "rails_helper"
require "rake"
require "tempfile"

RSpec.describe Catalog::PackageScan do
  let(:food) { create(:item, image_url: "https://cdn.barbora.lt/products/a.jpg") }
  let(:client) { instance_double(Retail::Client) }
  let(:panel) { "100 g\nEnerginė vertė 76 kJ / 18 kcal\nRiebalai 0,5 g\nAngliavandeniai 2.5 g\nBaltymai 0 g\nDruska 10 g" }

  it "reads single English or Lithuanian columns, excluding thresholds and conflicting rows" do
    expect(Catalog::PhotoLabel.read(panel)).to eq(calories_per_100g: 18, fat_per_100g: 0.5,
      carbohydrate_per_100g: 2.5, protein_per_100g: 0, salt_per_100g: 10)
    expect(Catalog::PhotoLabel.read("100 ml\nEnergy: 42 kcal\nFat <1 g\nSalt 101 g\nProtein 0 g\nProtein 1 g\nSalt 0.4 g"))
      .to eq(calories_per_100ml: 42)
    expect(Catalog::PhotoLabel.read("100ml\nSalt 101g\nFat 0.001 g")).to be_empty
    expect(Catalog::PhotoLabel.read("100 g/ml\nFat 3 g")).to be_empty
    expect(Catalog::PhotoLabel.read("100 g\nper serving\nFat 3g")).to be_empty
    expect(Catalog::PhotoLabel.read("100 g 100 ml\nFat 2g")).to be_empty
    expect(Catalog::PhotoLabel.read("Fat 2g")).to be_empty
  end

  it "uses a bounded raster input and emits only validated evidence without writing to the food" do
    allow(Retail::Client).to receive(:new).and_return(client)
    allow(client).to receive(:download).with(food.image_url).and_return("photo")
    expect(Catalog::PhotoDecoder).to receive(:raster).with("photo", described_class::NORMALIZE).and_return("png")
    expect(Open3).to receive(:capture3).with("node", end_with("scanner.cjs"), stdin_data: "png", binmode: true)
      .and_return([ { text: panel, barcode: "96385074" }.to_json, "", double(success?: true) ])
    expect(described_class.call(food)).to include(status: "unverified", image_url: food.image_url, barcode: "96385074")
    expect(food.reload.barcode).to be_nil
    allow(client).to receive(:download).and_raise(Retail::Client::Missing)
    expect(described_class.call(food)).to be_nil
    allow(client).to receive(:download).and_raise(Retail::Client::Blocked)
    expect { described_class.call(food) }.to raise_error(Retail::Client::Blocked)
    expect(described_class.call(create(:item))).to be_nil
  end

  it "scans a local file privately and reports invalid or oversized input" do
    Tempfile.create do |file|
      path = file.path
      expect(described_class.call(food, path: path)).to be_nil
      file.write("invalid")
      file.flush
      expect(described_class.call(food, path: path)).to be_nil
      file.truncate(Retail::Client::MAX_BYTES + 1)
      expect(described_class.call(food, path: path)).to be_nil
      file.truncate(1)
      allow(Catalog::PhotoDecoder).to receive(:raster).and_return("png")
      allow(Open3).to receive(:capture3).and_return([ { text: panel, barcode: "00000000" }.to_json, "", double(success?: true) ],
        [ "", "", double(success?: false) ])
      result = described_class.call(food, path: path)
      expect(result.keys).to contain_exactly(:item_id, :name, :pack, :nutrients, :status)
      expect { described_class.call(food, path: path) }.to raise_error(RuntimeError, /scanner failed/)
    end
  end

  it "bounds batches, permits a single local scan and includes a cursor even when unreadable" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:scan_labels")
    task = Rake::Task["catalog:scan_labels"]
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("PHOTO_FILE").and_return(nil)
    allow(ENV).to receive(:[]).with("ITEM_ID").and_return(nil)
    allow(described_class).to receive(:call).and_return(nil, { item_id: food.id, status: "unverified" })
    expect { task.execute }.to output(/unavailable/).to_stdout
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("LIMIT", "20").and_return("0")
    expect { task.execute }.to raise_error(SystemExit)
    allow(ENV).to receive(:[]).with("PHOTO_FILE").and_return("local.png")
    expect { task.execute }.to raise_error(SystemExit)
    allow(ENV).to receive(:[]).with("ITEM_ID").and_return(food.id.to_s)
    expect { task.execute }.to output(/unverified/).to_stdout
  end
end
