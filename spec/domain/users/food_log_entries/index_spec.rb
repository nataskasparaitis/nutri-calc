require "rails_helper"

RSpec.describe Users::FoodLogEntries::Index do
  let(:user) { create(:user) }

  def index(user_id: user.id, page: nil, per_page: nil, eaten_on: nil)
    described_class.for(user: user, user_id: user_id, page: page, per_page: per_page, eaten_on: eaten_on)
  end

  it "returns an empty page for a new user" do
    expect(index[:food_log_entries]).to eq([])
    expect(index[:pagination]).to include(total_entries: 0, total_pages: 0)
  end

  it "denies another user's path" do
    expect { index(user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "paginates only the owner's records in a stable order" do
    second = create(:food_log_entry, user: user)
    create(:food_log_entry, :for_recipe, user: user)
    create(:food_log_entry)
    result = index(page: "2", per_page: "1")
    expect(result[:food_log_entries].pluck(:id)).to eq([ second.id ])
    expect(result[:pagination]).to eq(current_page: 2, per_page: 1, total_pages: 2, total_entries: 2)
    expect(index(page: 3, per_page: 1)[:food_log_entries]).to be_empty
  end
end
