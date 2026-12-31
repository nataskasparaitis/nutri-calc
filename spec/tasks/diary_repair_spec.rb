require "rails_helper"
require "rake"

RSpec.describe "diary:repair_nutrition" do
  it "previews by default and applies only with explicit opt-in" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("diary:repair_nutrition")
    task = Rake::Task["diary:repair_nutrition"]
    entry = create(:food_log_entry, item: create(:item, protein_per_100g: nil), grams: 50)
    entry.item.update_column(:protein_per_100g, 12)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APPLY").and_return(nil)
    expect { task.execute }.to output(/"entries":1,.*"applied":false/).to_stdout
    expect(entry.reload.nutrition["protein"]).to be_nil

    allow(ENV).to receive(:[]).with("APPLY").and_return("1")
    expect { task.execute }.to output(/"entries":1,.*"applied":true/).to_stdout
    expect(entry.reload.nutrition["protein"]).to eq(6)
    expect { task.execute }.to output(/"entries":0,/).to_stdout
  end
end
