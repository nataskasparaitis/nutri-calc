require "rails_helper"
require "rake"

RSpec.describe "catalog:recover_packs" do
  it "previews candidates by default" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:recover_packs")
    expect(Catalog::MissingPack).to receive(:call).with(apply: false).and_return([])
    expect { Rake::Task["catalog:recover_packs"].execute }.to output("[]\n").to_stdout
  end
end
