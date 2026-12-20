require "rails_helper"

RSpec.describe Users::FavoriteItems::Destroy do
  let(:user) { create(:user) }
  let(:item) { create(:item) }
  let(:favorite) { create(:favorite_item, user: user, item: item) }

  def run_action(user_id: user.id)
    described_class.for(user: user, user_id: user_id, id: favorite.id)
  end

  it "rejects a foreign path" do
    expect { run_action(user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "removes the membership" do
    expect(run_action).to be_destroyed
    expect(item.reload).to be_persisted
  end
end
