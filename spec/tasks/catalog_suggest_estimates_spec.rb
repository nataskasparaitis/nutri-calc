require "rails_helper"
require "rake"

RSpec.describe "catalog:suggest_estimates" do
  it "previews candidates by default" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:suggest_estimates")
    expect(Catalog::Composition).to receive(:suggest).with(apply: false).and_return([])
    expect { Rake::Task["catalog:suggest_estimates"].execute }.to output("[]\n").to_stdout
  end
end
