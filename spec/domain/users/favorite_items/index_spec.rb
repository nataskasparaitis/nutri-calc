require "rails_helper"

RSpec.describe Users::FavoriteItems::Index do
  let(:user) { create(:user) }

  def index(user_id: user.id, page: nil, per_page: nil)
    described_class.for(user: user, user_id: user_id, page: page, per_page: per_page, category: nil, restaurant: nil, groceries_only: false, search: nil)
  end

  it "returns an empty page for a new user" do
    expect(index[:favorite_items]).to eq([])
    expect(index[:pagination]).to include(total_entries: 0, total_pages: 0)
  end

  it "denies another user's path" do
    expect { index(user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "paginates only the owner's records in a stable order" do
    second = create(:favorite_item, user: user)
    create(:favorite_item, user: user)
    deleted = create(:favorite_item, user: user)
    deleted.item.update!(deleted_at: Time.current)
    create(:favorite_item)
    result = index(page: "2", per_page: "1")
    expect(result[:favorite_items].pluck(:id)).to eq([ second.id ])
    expect(result[:pagination]).to eq(current_page: 2, per_page: 1, total_pages: 2, total_entries: 2)
    expect(index(page: 3, per_page: 1)[:favorite_items]).to be_empty
  end
end
