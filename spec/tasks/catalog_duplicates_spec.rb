require "rails_helper"
require "rake"

RSpec.describe "catalog:duplicates" do
  it "prints a read-only JSON report" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:duplicates")
    expect { Rake::Task["catalog:duplicates"].execute }.to output("[]\n").to_stdout
  end
end
