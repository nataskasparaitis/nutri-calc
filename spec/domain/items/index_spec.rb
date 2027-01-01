require "rails_helper"

RSpec.describe Items::Index do
  def index(page: nil, per_page: nil)
    described_class.for(page: page, per_page: per_page, search: nil, category: nil, restaurant: nil, groceries_only: false)
  end

  it "breaks popularity ties by name and paginates active items" do
    banana = create(:item, name: "Banana", category: "produce")
    apple = create(:item, name: "Apple")
    create(:item, :deleted, name: "Avocado")

    expect(index).to eq(
      has_other_foods: false, available_restaurants: [],
      items: [ apple, banana ].map { |item| Items::Serialize.for(item: item).merge(favorite_count: 0, ingredient_version: item.ingredient_version) },
      pagination: { current_page: 1, total_pages: 1, total_entries: 2, per_page: Paginate::DEFAULT_PER_PAGE }
    )
  end

  it "returns the requested page" do
    %w[A B C].each { |name| create(:item, name: name) }
    result = index(page: 2, per_page: 2)
    expect(result[:items].pluck(:name)).to eq(%w[C])
    expect(result[:pagination]).to eq(current_page: 2, total_pages: 2, total_entries: 3, per_page: 2)
  end
end
