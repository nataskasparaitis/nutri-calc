require "rails_helper"

RSpec.describe Catalog::OtherPack do
  let(:target) { create(:item, name: "Varškė Šilas, 200 g", package_weight_grams: 200, salt_per_100g: nil) }
  let(:source) { create(:item, name: "Varškė Šilas, 0,5 kg", package_weight_grams: 500) }
  let(:admin) { create(:user, admin: true) }

  before do
    create(:store_item, item: target)
    create(:store_item, item: source)
  end

  it "previews an exact variant, queues only once and rechecks both sizes before approval" do
    create(:store_item, item: create(:item, name: "Garden herbs"))
    expect(described_class.suggest.sole[:outcome]).to eq("review")
    expect(NutritionMatch.count).to eq(0)
    described_class.suggest(apply: true)
    expect(described_class.suggest(apply: true).sole[:outcome]).to eq("unchanged")
    review = Catalog::MatchReview.new(NutritionMatch.pending.sole)
    expect(review.details).to include(reason: "different_pack", source_pack: { package_weight_grams: 500 })
    expect(target.reload.salt_per_100g).to be_nil
    source.update_column(:package_weight_grams, 400)
    expect { review.decide!("accept", admin) }.to raise_error(Catalog::MatchReview::Changed)
    source.update_column(:package_weight_grams, 500)
    review.decide!("accept", admin)
    expect(target.reload.salt_per_100g).to eq(0.01)
    expect(target.package_weight_grams).to eq(200)
  end

  it "excludes ambiguous sources and stale or missing products" do
    create(:store_item, item: create(:item, name: "Varškė Šilas 300 g", package_weight_grams: 300, salt_per_100g: 5))
    expect(described_class.suggest).to be_empty
    source.update!(deleted_at: Time.current)
    expect(described_class.propose(target, source, true)).to be_nil
  end

  it "requires identical wording, dimensions, declared size, barcode compatibility and consistent values" do
    expect(described_class.parse("Milk 500 ml")).to be_nil
    expect(described_class.parse("Garden fruit 2 x 200 g")).to be_nil
    expect(described_class.parse("Garden fruit 300g / 150g")).to be_nil
    expect(described_class.compatible?(target, build(:item, name: "Varškė Šilas braškių 500 g"))).to be(false)
    expect(described_class.compatible?(target, build(:item, name: "Varškė Šilas 500 ml"))).to be(false)
    target.package_weight_grams = 250
    expect(described_class.compatible?(target, source)).to be(false)
    target.package_weight_grams = 200
    target.fat_per_100g = 4
    expect(described_class.compatible?(target, source)).to be(false)
    target.gtin = "00000096385074"
    source.gtin = "00036000291452"
    expect(described_class.compatible?(target, source)).to be(false)
  end

  it "can compare full volume labels but never changes the reference unit" do
    small = Item.new(name: "Orange drink 250 ml")
    large = Item.new(name: "Orange drink 1 l", package_volume_ml: 1000, **Item::VOLUME_NUTRIENTS.index_with(0))
    expect(described_class.compatible?(small, large)).to be(true)
    small.calories_per_100g = 0
    expect(described_class.compatible?(small, large)).to be(false)
  end
end
