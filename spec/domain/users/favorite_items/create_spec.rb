require "rails_helper"

RSpec.describe Users::FavoriteItems::Create do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def run_action(user_id: user.id)
    described_class.for(user: user, user_id: user_id, item_id: item.id)
  end

  it "rejects a foreign path" do
    expect { run_action(user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "saves the item once" do
    expect(run_action).to have_attributes(user: user, item: item)
    expect { run_action }.to raise_error(ActiveRecord::RecordInvalid)
  end
end
