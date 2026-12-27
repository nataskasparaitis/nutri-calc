require "rails_helper"

RSpec.describe Catalog::BarboraProduct do
  let(:url) { "https://barbora.lt/p/bread" }
  let(:image) { "https://cdn.barbora.lt/products/test.png" }
  let(:name) { "Bread, 500 g" }
  let(:item) { { id: "123", status: "active", title: name, isAlcohol: false, url: "bread", imagesOriginal: [ 0 ],
    comparativeUnit: { type: "kg" }, netAmount: 500, nutrients: { calories: { value: 250 }, fat: { value: 0 } } } }

  def encode(row, table)
    row.to_h do |field, value|
      nested = value.is_a?(Hash) ? encode(value, table) : value
      table.push(field.to_s, nested)
      [ "_#{table.size - 2}", table.size - 1 ]
    end
  end

  def page
    table = [ image ]
    data = encode(item, table)
    table << data
    Nokogiri::HTML(<<~HTML)
      <div data-cnstrc-item-id="123" data-cnstrc-product-detail="true"><h1>#{name}</h1></div>
      <script>#{Retail::BarboraData::PREFIX}#{table.to_json.to_json});</script>
    HTML
  end

  def read
    described_class.new(page, url).read
  end

  it "parses the correct public product and never fills in omitted nutrients" do
    store = Store.find_or_create_by!(source: "barbora", area: "")
    expect(read).to include(unverified_label: { "calories" => 250, "fat" => 0 })
    item[:nutrients][:servingSize] = "100 g"
    allow_any_instance_of(Retail::Client).to receive(:get).with(url).and_return(page)
    result = Catalog::Reader.new(store).read(url: url, external_id: "123")
    expect(result).to include(package_weight_grams: 500, calories_per_100g: 250, fat_per_100g: 0, image_url: image)
    expect(result).not_to have_key(:protein_per_100g)
    item[:nutrients][:fat][:value] = "unknown"
    expect(read).not_to have_key(:fat_per_100g)
    item[:netAmount] = 400
    expect(read).not_to have_key(:package_weight_grams)
    item[:imagesOriginal] = []
    item[:comparativeUnit] = { type: "pcs" }
    expect(read).not_to have_key(:image_url)
  end

  it "uses net amounts only for matching units" do
    name.replace("Water")
    item[:comparativeUnit] = { type: "l" }
    expect(read[:package_volume_ml]).to eq(500)
    expect(read.keys & Item::LABEL_FIELDS).to be_empty
    item[:nutrients][:servingSize] = "100 g"
    expect(read).to include(calories_per_100g: 250, package_volume_ml: 500)
    item[:nutrients][:servingSize] = "100 ml"
    expect(read).to include(calories_per_100ml: 250, fat_per_100ml: 0)
    expect(read).not_to have_key(:calories_per_100g)
    item[:title] = "Other"
    expect(read).to be_nil
    item[:isAlcohol] = true
    expect(read).to be_nil
    item.merge!(title: name, categoryPathUrl: "c/XYZ/gerimai/alus")
    expect(read).to include(package_volume_ml: 500)
    broken = page
    broken.at_css("div").remove
    expect { described_class.new(broken, url).read }.to raise_error(Retail::Client::Failure)
  end
end
