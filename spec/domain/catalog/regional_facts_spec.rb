require "rails_helper"

RSpec.describe Catalog::RegionalFacts do
  let(:record) do
    { code: "0036000291452", countries_tags: %w[en:lithuania], brands: "Test", product_name_lt: "Varškė",
      quantity: "200 g", nutrition_data_per: "100g", nutriments: { "salt_100g" => 0, "other" => 1 } }
  end

  it "streams the compressed export and writes only compatible labels in the existing suggestion format" do
    Dir.mktmpdir do |dir|
      source = File.join(dir, "all.jsonl.gz")
      target = File.join(dir, "regional.jsonl")
      Zlib::GzipWriter.open(source) do |file|
        file.puts("en:lithuania garbage", "[]", record.to_json)
        [ { code: "invalid" }, { countries_tags: %w[en:latvia], note: "en:lithuania" }, { quantity: nil },
          { product_name_lt: "" }, { nutrition_data_per: "serving" }, { nutriments: {} } ].each do |change|
          file.puts(record.merge(change).to_json)
        end
      end
      expect(described_class.new.extract(source, target)).to include(rows: 9, labels: 1)
      expect(JSON.parse(File.read(target)).fetch("nutriments")).to eq("salt_100g" => 0)
      labels = []
      Catalog::FactsLabel.each_local(target) { |label| labels << label }
      evidence = labels.sole.evidence(Item.new(package_weight_grams: 200))
      expect(evidence).to include(source: "Open Food Facts (ODbL)", nutrients: { salt_per_100g: 0 })
    end
  end

  it "supports multiple markets and never replaces an extract with empty or truncated data" do
    Dir.mktmpdir do |dir|
      input = File.join(dir, "products.jsonl")
      output = File.join(dir, "lt.jsonl")
      File.write(input, record.merge(countries_tags: %w[en:latvia]).to_json)
      extractor = described_class.new(markets: "en:lithuania, en:latvia")
      expect(extractor.extract(input, output)).to include(labels: 1)
      prior = File.binread(output)
      expect { described_class.new.extract(input, output) }.to raise_error(ArgumentError, /No usable/)
      expect { extractor.extract(input, input) }.to raise_error(ArgumentError, /separate/)
      File.write(input + ".gz", "broken")
      expect { extractor.extract(input + ".gz", output) }.to raise_error(Zlib::GzipFile::Error)
      expect(File.binread(output)).to eq(prior)
    end
    expect { described_class.new(markets: "") }.to raise_error(ArgumentError)
    expect { described_class.new(markets: "lt") }.to raise_error(ArgumentError)
  end
end
