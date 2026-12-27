require "rails_helper"

RSpec.describe Retail::Lastmile do
  let(:slug) { "Varske-500-g-123" }
  let(:url) { "https://www.lastmile.lt/chain/IKI/product/#{slug}" }
  let(:name) { "Varškė, 500 g" }
  let(:image) { "https://client.lastmile-delivery.pickitoo.app/media/example.webp" }
  let(:offer) { { "p" => 2.49 } }
  let(:data) do
    {
      "name" => { "lt" => name }, "erpCode" => "123", "chainId" => "CvKfTzV4TN5U8BTMF1Hl",
      "slugs" => [ slug ], "isActive" => true, "isApproved" => true, "constraintCode" => "fresh",
      "conversionMeasure" => "KG", "conversionValue" => 0.5, "photoUrl" => image,
      "nutrition" => { "servingSize" => "100 g", "energy" => "500 kJ / 121 kcal", "fat" => "7", "carbs" => "2,7", "protein" => "12", "salt" => "0,9" },
      "hasNutritions" => true, "isInStock" => true, "prc" => offer
    }
  end

  def page(product = data, chain: "IKI", main: "", regular: "2.49 €")
    # Use the same reference assignments and boolean notation as the public page.
    body = product.to_json.sub('"name":', 'name:$R[2]=').gsub(":true", ":!0").gsub(":false", ":!1")
    Nokogiri::HTML(<<~HTML)
      <h1 data-testid="product-productName-text">#{name}</h1>
      <span data-testid="product-productErpCode-text">#<!-- -->123</span>
      <span data-testid="productPage-regularPrice-text">#{regular}</span>
      <span data-testid="productPage-mainPrice-text">#{main}</span>
      <script>data={product:$R[1]=#{body},chainSlug:"#{chain}",rest:null}</script>
    HTML
  end

  def read(document = page)
    allow_any_instance_of(Retail::Client).to receive(:get).with(url).and_return(document)
    described_class.read(url)
  end

  it "reads a verified IKI product, including all five label fields" do
    expect(described_class.product?(url)).to be(true)
    expect(described_class.allowed?(url + "?a=1")).to be(false)
    expect(described_class.allowed?(url.sub("www.lastmile.lt", "www.lastmile.lt.example"))).to be(false)
    expect(read).to include(external_id: "123", source_url: url, name: name, package_weight_grams: 500, image_url: image,
      calories_per_100g: 121, protein_per_100g: 12, carbohydrate_per_100g: 2.7, price: { price_cents: 249 })
    expect(read).to include(fat_per_100g: 7, salt_per_100g: 0.9)
  end

  it "rejects other merchants, redirects to other products and stale or hidden records" do
    expect { read(page(chain: "Other")) }.to raise_error(described_class::Unsupported)
    { "chainId" => "Other", "slugs" => [ "other" ], "erpCode" => "124", "name" => { "lt" => "Other" },
      "isActive" => false, "isApproved" => false }.each do |key, value|
      expect { read(page(data.merge(key => value))) }.to raise_error(described_class::Unsupported)
    end
  end

  it "rejects missing and malformed data without executing script content" do
    expect { read(Nokogiri::HTML("<html/>")) }.to raise_error(described_class::Unsupported)
    broken = page
    broken.at_css("script").content = 'product:$R[1]=someFunction(),chainSlug:"IKI",'
    expect { read(broken) }.to raise_error(described_class::Unsupported)
  end

  it "accepts verified alcohol by volume without inventing nutrition" do
    data.merge!("constraintCode" => "alcohol", "conversionMeasure" => "L", "hasNutritions" => false)
    result = read
    expect(result[:package_volume_ml]).to eq(500)
    expect(Items::Category.for(**result)).to eq("alcohol")
    expect(result).not_to have_key(:calories_per_100ml)
  end

  it "rejects non-liquid restricted items and skips household goods" do
    expect { read(page(data.merge("constraintCode" => "alcohol"))) }.to raise_error(described_class::Unsupported)
    expect { read(page(data.merge("constraintCode" => "unknown"))) }.to raise_error(described_class::Unsupported)
    household = Retail::LastmileLabel.new(data.merge("hasNutritions" => false))
    expect(household.food?("Indaplovių tabletės")).to be(false)
    expect(Retail::LastmileLabel.new(data).food?("Pašaras katėms")).to be(false)
    expect(Retail::LastmileLabel.new(data).food?("Visavertis sausas ėdalas kačiukams su vištiena")).to be(false)
  end

  it "allows produce with missing nutrients and never substitutes zero" do
    data.merge!("nutrition" => nil, "hasNutritions" => false, "photoUrl" => "https://example.org/a.jpg")
    expect(read.keys & (Item::NUTRIENTS + [ :image_url ])).to be_empty
    expect(Retail::LastmileLabel.new(data).food?("Gazuotas mineralinis vanduo")).to be(true)
  end

  it "uses fresh-food names and labeled macros without inferring an unlabeled calorie amount" do
    label = Retail::LastmileLabel.new(data.merge("hasNutritions" => false))
    expect(label.food?("Mažieji špinatai IKI")).to be(true)
    expect(label.food?("Rausvieji svogūnai")).to be(true)
    data["nutrition"]["energy"] = "500/121"
    expect(read).not_to have_key(:calories_per_100g)
    expect(read[:fat_per_100g]).to eq(7)
    expect(Retail::LastmileLabel.new(data.merge("nutrition" => {})).food?("Unknown")).to be(false)
  end

  context "with a drink label" do
    let(:name) { "Milk, 0.5 l" }

    it "reads volume labels independently of grams" do
      data["conversionMeasure"] = "L"
      expect(read).to include(calories_per_100g: 121)
      data["nutrition"]["servingSize"] = "100 ml"
      expect(read).to include(calories_per_100ml: 121, protein_per_100ml: 12)
      expect(read).not_to have_key(:calories_per_100g)
    end
  end

  it "preserves units and refuses to turn nutrition by volume into nutrition by weight" do
    data["conversionMeasure"] = "L"
    data["nutrition"].delete("servingSize")
    expect(read).to include(package_volume_ml: 500, package_weight_grams: 500)
    expect(read[:unverified_label]).to include("calories" => 121)
    expect(read.keys & Item::NUTRIENTS).to be_empty
    data["conversionMeasure"] = "PCS"
    expect(read).to include(review_quantity: true)
    data["conversionValue"] = 10
    expect(read).to include(package_count: 10)
    data["conversionMeasure"] = "unknown"
    expect(read).to include(review_quantity: true)
  end

  it "discards invalid values but keeps explicit zeroes" do
    data["nutrition"].merge!("fat" => "0", "protein" => "101", "salt" => "< 1")
    expect(read).to include(fat_per_100g: 0)
    expect(read.keys & %i[protein_per_100g salt_per_100g]).to be_empty
  end

  it "distinguishes unavailable products and uncertain prices" do
    expect(read(page(data.merge("isInStock" => false)))[:price]).to eq(available: false)
    expect(read(page(data.merge("isInStock" => nil)))).not_to have_key(:price)
    expect(read(page(regular: "9.99 €"))).not_to have_key(:price)
    expect(read(page(data.merge("prc" => { "p" => 0 })))).not_to have_key(:price)
  end

  it "records only confirmed public discounts and marks loyalty conditions" do
    expiry = "2027-01-03T22:00:00Z"
    offer.merge!("l" => 1.99, "ltill" => expiry)
    expect(read(page(main: "1.99 €"))[:price]).to eq(price_cents: 249, discount_price_cents: 199,
      loyalty: "iki", valid_until: Time.iso8601(expiry))
    offer.merge!("s" => 2.09, "still" => expiry)
    expect(read(page(main: "2,09 €"))[:price]).to eq(price_cents: 249, discount_price_cents: 209,
      valid_until: Time.iso8601(expiry))
    expect(read(page(main: "0.99 €"))[:price]).to eq(price_cents: 249)
    offer["still"] = "unknown"
    expect(read(page(main: "2.09 €"))[:price]).to eq(price_cents: 249)
    data["promo"] = { "minimum" => 3 }
    expect(read(page(main: "1.99 €"))[:price]).to eq(price_cents: 249)
  end
end
