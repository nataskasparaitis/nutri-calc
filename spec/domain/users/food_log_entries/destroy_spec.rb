require "rails_helper"

RSpec.describe Users::FoodLogEntries::Destroy do
  let(:user) { create(:user) }
  let(:entry) { create(:food_log_entry, user: user) }

  def destroy(user_id: user.id, id: entry.id)
    described_class.for(user: user, user_id: user_id, id: id)
  end

  it "rejects a foreign path and hides foreign entries" do
    expect { destroy(user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
    expect { destroy(id: create(:food_log_entry).id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "removes the portion without touching its source" do
    item = entry.item
    expect(destroy).to be_destroyed
    expect(item.reload).to be_persisted
  end
end
