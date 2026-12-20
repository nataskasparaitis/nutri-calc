require "rails_helper"

RSpec.describe Users::FoodLogEntries::Update do
  let(:user) { create(:user) }
  let(:entry) { create(:food_log_entry, user: user) }

  def update(user_id: user.id, id: entry.id, attributes: { grams: 25 })
    described_class.for(user: user, user_id: user_id, id: id, attributes: attributes)
  end

  it "rejects a foreign path and hides foreign entries" do
    expect { update(user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
    expect { update(id: create(:food_log_entry).id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "changes only supplied fields and keeps ownership" do
    expect(update(attributes: { grams: 20, user_id: 0 }).reload).to have_attributes(
      user: user, item: entry.item, eaten_on: entry.eaten_on, grams: 20
    )
  end
end
