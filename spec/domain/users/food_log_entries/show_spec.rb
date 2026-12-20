require "rails_helper"

RSpec.describe Users::FoodLogEntries::Show do
  let(:user) { create(:user) }
  let(:entry) { create(:food_log_entry, user: user) }

  def show(user_id: user.id, id: entry.id)
    described_class.for(user: user, user_id: user_id, id: id)
  end

  it "rejects a foreign path and hides foreign entries" do
    expect { show(user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
    expect { show(id: create(:food_log_entry).id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "finds a portion by its URL id" do
    expect(show(id: entry.id.to_s)).to eq(entry)
  end
end
