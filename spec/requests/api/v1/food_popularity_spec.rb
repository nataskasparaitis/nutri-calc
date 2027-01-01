require "rails_helper"

RSpec.describe "Food popularity" do
  let(:viewer) { create(:user) }
  let(:popular) { create(:item, name: "Rye bread", category: "bakery") }
  let(:other) { create(:item, name: "Apple bread", category: "bakery") }
  let(:root) { "/api/v1/users/#{viewer.id}" }

  def log_in
    post api_v1_session_path, params: { email: viewer.email, password: viewer.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  it "ranks the whole catalog and each category before pagination, including ties and zeroes" do
    create_list(:favorite_item, 2, item: popular)
    create(:favorite_item, item: other)
    tied = create(:item, name: "Banana bread", category: "bakery")
    create(:favorite_item, item: tied)
    plain = create(:item, name: "Bread", category: "bakery")
    fruit = create(:item, name: "Pear", category: "produce")
    create_list(:favorite_item, 3, item: fruit)

    get api_v1_items_path, params: { per_page: 2 }
    expect(response.parsed_body.fetch("items").pluck("id", "favorite_count")).to eq([ [ fruit.id, 3 ], [ popular.id, 2 ] ])
    get api_v1_items_path, params: { category: "bakery", per_page: 2 }
    expect(response.parsed_body.fetch("items").pluck("id", "favorite_count")).to eq([ [ popular.id, 2 ], [ other.id, 1 ] ])
    expect(response.parsed_body.fetch("pagination")).to include("total_entries" => 4, "total_pages" => 2)
    get api_v1_items_path, params: { category: "bakery", per_page: 2, page: 2 }
    expect(response.parsed_body.fetch("items").pluck("id", "favorite_count")).to eq([ [ tied.id, 1 ], [ plain.id, 0 ] ])

    get api_v1_items_path, params: { search: "bread" }
    expect(response.parsed_body.fetch("items").pluck("id")).to eq([ plain.id, popular.id, other.id, tied.id ])
  end

  it "loads totals with the page instead of querying separately for each food" do
    create_list(:favorite_item, 5, user: viewer)
    queries = []
    count = ->(event) { queries << event.payload[:sql] if event.payload[:sql].start_with?("SELECT") }
    ActiveRecord::Base.uncached do
      ActiveSupport::Notifications.subscribed(count, "sql.active_record") do
        Items::Index.for(search: nil, category: nil, restaurant: nil, groceries_only: false, page: 1, per_page: 5)
        Users::FavoriteItems::Index.for(user: viewer, user_id: viewer.id, category: nil, restaurant: nil, groceries_only: false, search: nil, page: 1, per_page: 5)
      end
    end
    # Each collection reads its page, pagination total and available categories.
    expect(queries.size).to be <= 6
  end

  it "returns exact totals as different people save and unsave a food" do
    log_in
    first = create(:favorite_item, item: popular)
    post "#{root}/favorite_items", params: { item_id: popular.id }, as: :json
    saved = response.parsed_body.fetch("favorite_item")
    expect(saved.dig("item", "favorite_count")).to eq(2)
    delete "#{root}/favorite_items/#{saved.fetch('id')}"
    get api_v1_item_path(popular)
    expect(response.parsed_body.dig("item", "favorite_count")).to eq(1)
    first.destroy!
    get api_v1_item_path(popular)
    expect(response.parsed_body.dig("item", "favorite_count")).to eq(0)
  end

  it "counts everyone but returns only the viewer's saved foods and membership IDs" do
    log_in
    saved = create(:favorite_item, user: viewer, item: popular)
    create(:favorite_item, item: popular)
    create(:favorite_item, user: viewer, item: other)
    create(:favorite_item, item: create(:item, category: "bakery"))

    get "#{root}/favorite_items", params: { category: "bakery", per_page: 1 }
    result = response.parsed_body
    expect(result.dig("pagination", "total_entries")).to eq(2)
    expect(result.fetch("favorite_items").sole).to include("id" => saved.id, "item" => include("id" => popular.id, "favorite_count" => 2))
  end

  it "searches inside each personal list before paging and keeps the collection's category choices" do
    log_in
    target = create(:item, name: "Ruginė duona", category: "bakery", package_weight_grams: 500, barcode: "4006381333931")
    fruit = create(:item, name: "Apple", category: "produce")
    [ target, fruit, other ].each do |food|
      create(:favorite_item, user: viewer, item: food)
      create(:food_log_entry, user: viewer, item: food)
    end
    foreign = create(:item, name: "Ruginė duona kita", category: "bakery", package_weight_grams: 500)
    create(:favorite_item, item: foreign)
    create(:food_log_entry, item: foreign)

    %w[favorite_items items/recent items/frequent].each do |view|
      [ "rugine 500g", "4006381333931", "du" ].each do |term|
        get "#{root}/#{view}", params: { search: term, per_page: 1, category: "bakery" }
        result = response.parsed_body
        expect(result.fetch("available_categories")).to contain_exactly("produce", "bakery")
        expect(result.dig("pagination", "total_entries")).to eq(1)
        foods = result["items"] || result.fetch("favorite_items").pluck("item")
        expect(foods.sole.fetch("id")).to eq(target.id)
      end

      get "#{root}/#{view}", params: { search: "rugine", category: "produce" }
      expect(response.parsed_body.dig("pagination", "total_entries")).to eq(0)
    end
  end

  it "ranks within a history category without multiplying votes or changing the default history" do
    log_in
    create(:favorite_item, item: popular)
    create_list(:food_log_entry, 2, user: viewer, item: popular, eaten_on: Date.yesterday)
    create_list(:food_log_entry, 3, user: viewer, item: other, eaten_on: Date.current)
    %w[recent frequent].each do |view|
      get "#{root}/items/#{view}"
      expect(response.parsed_body.fetch("items").pluck("id", "favorite_count")).to eq([ [ other.id, 0 ], [ popular.id, 1 ] ])
      get "#{root}/items/#{view}", params: { category: "bakery", per_page: 1 }
      expect(response.parsed_body.fetch("items").sole).to include("id" => popular.id, "favorite_count" => 1)
    end
  end
end
