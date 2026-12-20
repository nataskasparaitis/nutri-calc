require "rails_helper"

RSpec.describe Users::FoodLogEntries::Create do
  let(:user) { create(:user) }
  let(:attributes) { { grams: 12.5, eaten_on: Date.current, item_id: create(:item).id } }

  it "uses the authenticated user and ignores unexpected attributes" do
    entry = described_class.for(user: user, user_id: user.id.to_s, attributes: attributes.merge(user_id: 0))
    expect(entry.reload).to have_attributes(attributes.merge(user_id: user.id))
  end

  it "denies other users' paths" do
    expect { described_class.for(user: user, user_id: 0, attributes: attributes) }.to raise_error(Users::Errors::AccessDenied)
  end
end
