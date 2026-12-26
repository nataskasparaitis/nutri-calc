require "rails_helper"
require "rake"

RSpec.describe "catalog:repair_packs" do
  it "previews missing weights by default" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:repair_packs")
    expect(Catalog::PackRepair).to receive(:call).with(apply: false).and_return([])
    expect { Rake::Task["catalog:repair_packs"].execute }.to output("[]\n").to_stdout
  end
end
