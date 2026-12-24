FactoryBot.define do
  factory :store do
    source { "rimi" }
    sequence(:area) { |n| "District #{n}" }
  end

  factory :store_item do
    store
    item
    sequence(:external_id) { |n| "sku-#{n}" }
    original_name { item.name }
    source_url { "https://example.com/product/#{external_id}" }
  end

  factory :item_price do
    store_item
    checked_at { Time.current }
    price_cents { 179 }
  end
end
