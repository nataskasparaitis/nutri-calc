require "rails_helper"
require "rake"

RSpec.describe "catalog:status" do
  it "prints recent checkpoints" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:status")
    create(:user, admin: true).tap do |admin|
      CatalogRun.reserve!(store: Store.find_or_create_by!(source: "rimi", area: ""), user: admin, operation: "import")
    end
    expect { Rake::Task["catalog:status"].execute }.to output(/"state".*"queued"/).to_stdout
  end
end
