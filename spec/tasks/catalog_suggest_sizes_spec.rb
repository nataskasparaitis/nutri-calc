require "rails_helper"
require "rake"

RSpec.describe "catalog:suggest_sizes" do
  it "previews candidates by default" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:suggest_sizes")
    expect(Catalog::OtherPack).to receive(:suggest).with(apply: false).and_return([])
    expect { Rake::Task["catalog:suggest_sizes"].execute }.to output("[]\n").to_stdout
  end
end
