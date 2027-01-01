require "rails_helper"

RSpec.describe Items::Search do
  def results(term)
    described_class.new(term).call.to_a
  end

  it "requires the right dimension and total even when the words are reversed" do
    drink = create(:item, name: "Gazuotas gėrimas Coca-Cola", package_volume_ml: 2000)
    powder = create(:item, name: "Cola powder", package_weight_grams: 2000)
    create(:item, name: "Cola regular", package_volume_ml: 500)
    create(:item, :deleted, name: "Cola small", package_volume_ml: 2000)
    [ "cola 2l", "2,0 L gerimas cola", "cola 2000 ml", "2l", "cloa 2l" ].each do |q|
      expect(results(q)).to eq([ drink ])
    end
    expect(results("cola 2kg")).to eq([ powder ])
    expect(results("2000 g")).to eq([ powder ])
    expect(results("cola 2000")).to contain_exactly(drink, powder)
    expect(results("2000")).to contain_exactly(drink, powder)
    expect(results("cola 2010")).to be_empty
  end

  it "accepts decimal litres or kilograms without losing literal name matches" do
    drink = create(:item, name: "Coca-Cola Zero Zero Caffein", package_volume_ml: 1500)
    create(:item, name: "Cola", package_volume_ml: 150)
    fruit = create(:item, name: "Apples", package_weight_grams: 1250)
    milk = create(:item, name: "Milk 1.5%", package_volume_ml: 500)
    [ "cola 1.5", "cola 1,5", "cola 1.50", "cola 1500", "cola 1.5l" ].each do |q|
      expect(results(q)).to eq([ drink ])
    end
    expect(results("apples 1,25")).to eq([ fruit ])
    expect(results("milk 1.5")).to eq([ milk ])
    expect(results("milk 1,5")).to eq([ milk ])
    expect(results("1.5")).to contain_exactly(drink, milk)
    expect(results("cola 1.501")).to be_empty
  end

  it "ranks literal names ahead of shop aliases and counts each active result once" do
    other = create(:item, name: "A")
    create_list(:store_item, 2, item: other, original_name: "Lyd. sūrelis")
    exact = create(:item, name: "Lydytas sūrelis")
    extra = create(:item, name: "A lydytas surelis")
    create(:store_item, item: create(:item, :deleted), original_name: "Lydytas surelis")
    expect(results("lydytas surelis")).to eq([ exact, extra, other ])
    expect(results("lyd. surelis")).to contain_exactly(exact, extra, other)
    page = Items::Index.for(search: "lydytas surelis", category: nil, restaurant: nil, groceries_only: false, page: 2, per_page: 2)
    expect(page[:items].pluck(:id)).to eq([ other.id ])
    expect(page[:pagination][:total_entries]).to eq(3)
  end

  it "only offers close word matches on a miss, including swaps and longer typos" do
    drink = create(:item, name: "Juoda Cola")
    create(:store_item, item: drink, original_name: "Juoda Cola")
    create(:item, name: "Colostrum")
    create(:item, name: "ColaVanilla")
    expect(results("juoda cloa")).to eq([ drink ])
    expect(results("cola juoda")).to eq([ drink ])
    expect(results("a b c")).to be_empty
    expect(results("z" * 256)).to be_empty
    expect(results("a " * 25)).to be_empty
    expect(results("4006381333931")).to be_empty
    milk = create(:item, name: "Varškė pieninė")
    expect(results("varskes")).to eq([ milk ])
    expect(results("pieninezz")).to eq([ milk ])
    expect(results("zzzz")).to be_empty
    expect(results("varske 9%")).to be_empty
  end
end
