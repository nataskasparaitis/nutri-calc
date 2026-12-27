require "rails_helper"

RSpec.describe Retail::RimiProduct do
  it "reads six product labels without treating SKU as barcode" do
    expected = {
      813427 => [ 500, 102, 1.5, 0, 22, 0.2 ],
      150511 => [ 500, 276, 4.2, 50, 8.3, 1 ],
      285343 => [ 450, 228, 1.1, 45, 6.4, 1.2 ],
      299861 => [ 400, 304, 8.9, 41, 12, 0.9 ],
      4002308 => [ 300, 235, 0.9, 44, 8.1, 1.1 ],
      928472 => [ 500, 255, 2.3, 45, 11, 1.1 ]
    }
    expected.each do |sku, label|
      result = described_class.new(sample_page(sku), product_url(sku)).read
      expect([ result[:package_weight_grams], *result.fetch(:unverified_label).values_at(*Nutrition::Calculate::NUTRIENTS) ]).to eq(label)
      expect(result.keys & Item::LABEL_FIELDS).to be_empty
      expect(result).not_to have_key(:barcode)
    end
  end

  it "retains raw volume and unknown sizes without projecting nutrients onto grams" do
    page = Nokogiri::HTML(<<~HTML)
      <script type="application/ld+json">bad</script>
      <script type="application/ld+json">{"sku":"150511","name":"Milk","gtin13":"4006381333931"}</script>
      <div><dt>Grynasis kiekis</dt><dd>2 × 1 L</dd></div>
      <table><tr><td>100 ml</td></tr><tr><td>druska</td><td>0 g</td></tr></table>
    HTML
    reader = described_class.new(page, product_url)
    expect(reader.read).to include(package_volume_ml: 2000, package_count: 2, barcode: "4006381333931")
    expect(reader.read).not_to have_key(:image_url)
    expect(reader.read).to include(salt_per_100ml: 0)
    page.at_css("td").content = "Kiekis 100 g/ml"
    expect(reader.read).to include(unverified_label: { "salt" => 0 })
    expect(reader.read.keys & Item::LABEL_FIELDS).to be_empty
    page.at_css("dd").content = "loose"
    expect(reader.read).not_to have_key(:salt_per_100ml)
    page.at_css("td").content = "100 g"
    expect(reader.read).to include(salt_per_100g: 0)
    page.at_css("td").content = "100 g / 100 ml"
    expect(reader.read.keys & Item::LABEL_FIELDS).to be_empty
    page.at_css("table").remove
    expect(reader.read[:review_quantity]).to be(true)
  end

  it "rejects changed identity or damaged embedded HTML" do
    expect { described_class.new(sample_page, product_url(2)).read }.to raise_error(Retail::Client::Failure)
    page = sample_page
    page.css("script").last.content = "\n" + 'html: "<div class=\u0022product__details\u0G00"'
    expect { described_class.new(page, product_url).read }.to raise_error(Retail::Client::Failure)
  end

  it "leaves qualified amounts unknown" do
    table = Nokogiri::HTML("<table><tr><td>druska</td><td>&lt;0,2 g</td></tr></table>")
    expect(Retail::Label.read(table)).to be_empty
  end
end
