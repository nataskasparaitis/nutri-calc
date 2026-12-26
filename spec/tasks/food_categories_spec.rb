require "rails_helper"
require "rake"

RSpec.describe "catalog:categorize" do
  it "previews and applies suggestions without replacing a specific category" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:categorize")
    task = Rake::Task["catalog:categorize"]
    bread = create(:item, name: "Ruginė duona", category: "other")
    unknown = create(:item, name: "Mystery", category: "other")
    corrected = create(:item, name: "Duona", category: "snacks")
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APPLY").and_return(nil)
    expect { task.execute }.to output(/"bakery":1/).to_stdout
    expect(bread.reload.category).to eq("other")

    allow(ENV).to receive(:[]).with("APPLY").and_return("1")
    expect { task.execute }.to output(/"other":1/).to_stdout
    expect(bread.reload.category).to eq("bakery")
    expect(unknown.reload.category).to eq("other")
    expect(corrected.reload.category).to eq("snacks")
  end
end
