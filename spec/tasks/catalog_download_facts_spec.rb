require "rails_helper"
require "rake"
require "zlib"

RSpec.describe "catalog:download_facts" do
  it "fetches the archive to a temporary path and then extracts the requested regional subset" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:download_facts")
    Dir.mktmpdir do |dir|
      dump = File.join(dir, "all.gz")
      target = File.join(dir, "lt.jsonl")
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("OFF_DUMP", anything).and_return(dump)
      allow(ENV).to receive(:fetch).with("OFF_PRODUCTS_JSONL", anything).and_return(target)
      task = Rake::Task["catalog:download_facts"]
      context = task.actions.first.binding.receiver
      expect(context).to receive(:sh).with("curl", any_args, "--output", "#{dump}.part",
        "https://static.openfoodfacts.org/data/openfoodfacts-products.jsonl.gz") do
        Zlib::GzipWriter.open("#{dump}.part") do |gz|
          gz.puts({ code: "0036000291452", countries_tags: %w[en:lithuania], product_name: "Test", quantity: "1 kg",
            nutrition_data_per: "100g", nutriments: { "proteins_100g" => 5 } }.to_json)
        end
      end
      expect { task.execute }.to output(/"labels": 1/).to_stdout
      expect(JSON.parse(File.read(target)).fetch("product_name")).to eq("Test")
    end
  end
end
