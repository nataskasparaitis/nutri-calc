require "rails_helper"

RSpec.describe Catalog::MissingPack do
  def linked(name, **options)
    item = create(:item, name: name, **options)
    create(:store_item, item: item)
  end

  it "rechecks the food after locking before accepting a proposed size" do
    listing = linked("Juice, 2 l")
    candidate = described_class.new(listing.item)
    Item.find(listing.item_id).update!(package_volume_ml: 1500)
    expect(candidate.recover(true)).to be_nil
    expect(listing.reload.package_volume_ml).to be_nil
  end

  it "previews and fills missing weights, volume and multipacks once from agreeing listings" do
    bar = linked("Šokoladas, 0,25 kg")
    other = create(:store_item, item: bar.item, original_name: "Šokoladas 250 g", package_weight_grams: 250)
    drink = linked("Gėrimas, 4 × 330 ml", package_count: 4)
    juice = linked("Sultys 1 l")
    price = create(:item_price, store_item: bar)
    preview = described_class.call(apply: false)
    expect(preview.pluck(:id)).to contain_exactly(bar.item_id, drink.item_id, juice.item_id)
    expect(bar.reload.package_weight_grams).to be_nil
    expect(described_class.call(apply: true)).to eq(preview)
    expect(bar.item.reload.package_weight_grams).to eq(250)
    expect(other.reload.package_weight_grams).to eq(250)
    expect(drink.reload.package_attributes).to eq(package_count: 4, package_volume_ml: 1320)
    expect(juice.reload.package_volume_ml).to eq(1000)
    expect(price.reload.package).to eq({})
    expect(described_class.call(apply: true)).to be_empty
  end

  it "leaves ambiguous units, per-kilo foods, mixed packs, count-only and conflicting listings alone" do
    [ "Loose 1 kg", "Candy 100g", "Apple 1000g", "Sveriami 300g", "Box 200–300 g", "Oil 250 ml / 220 g",
      "Olives 300g/175g", "Eggs 6 vnt.", "Apie 250 g", "Plums", "BrandX250g", "Zero 0 g", "X 0.001 g",
      "Big 10000 kg", "Cubes 2x0g", "Mix 200 g + 50 g", "Alyvuogės, 360 g", "Mocarela, 210 g" ].each { |name| linked(name) }
    linked("Cookies 500g", package_count: 3)
    linked("Tea 220g", package_weight_grams: 200)
    linked("Retired 210g", deleted_at: Time.current)
    linked("Juice 500ml").update!(package_volume_ml: 600)
    linked("Cream 200 ml").update!(original_name: "Cream 180 ml")
    linked("Bread 400 g").store.update!(source: "lidl")
    expect(described_class.call(apply: true)).to be_empty
  end
end
