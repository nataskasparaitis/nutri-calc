require "rails_helper"
require "rake"

RSpec.describe "users admin tasks" do
  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("users:make_admin")
  end

  let!(:user) { create(:user) }

  def invoke(name, email)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("EMAIL").and_return(email)
    task = Rake::Task["users:#{name}"]
    task.reenable
    task.invoke
  end

  it "grants and revokes access only for the normalized email, including repeated calls" do
    other = create(:user)
    2.times do
      expect { invoke(:make_admin, "  #{user.email.upcase} ") }.to output(/admin=true/).to_stdout
      expect(user.reload).to be_admin
      expect(other.reload).not_to be_admin
    end
    expect { invoke(:remove_admin, user.email) }.to output(/admin=false/).to_stdout
    expect(user.reload).not_to be_admin
  end

  it "exits unsuccessfully for missing, blank or unknown addresses" do
    [ nil, " ", "unknown@example.com" ].each do |email|
      expect { invoke(:make_admin, email) }.to raise_error(SystemExit) { |error| expect(error.status).to eq(1) }
        .and output(/EMAIL|User not found/).to_stderr
    end
    expect(user.reload).not_to be_admin
  end
end
