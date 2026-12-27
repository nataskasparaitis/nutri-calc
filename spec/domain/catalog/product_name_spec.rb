require "rails_helper"

RSpec.describe Catalog::ProductName do
  def key(name, **pack)
    described_class.new(name, pack.presence || { package_weight_grams: 500 })
  end

  it "keeps the distinction between equivalent names and plausible suggestions" do
    cheese = key("PIK-NIK sūrio lazdelės, 40,0 % rieb., 0,5 kg")
    expect(cheese.similarity(key("Piknik surio lazdeles 40% riebumo,500g"))).to eq(:exact)
    expect(cheese.similarity(key("Pik Nik sūrio lazdelės 40 %"))).to eq(:close)
    expect(cheese.similarity(key("Pik Nik sūrio lazdelės"))).to eq(:close)
    expect(cheese.similarity(key("Pik Nik sūrio lazdelės 20 %"))).to be_nil
    expect(key("A&#039;B arbata").equivalent?(key("A’B arbata"))).to be(true)
  end

  it "separates opposing variants even with the same size" do
    soda = key("Gazuotas gėrimas COCA-COLA")
    [ "COCA COLA gėrimas ZERO", "Coca-Cola Cherry gėrimas", "Coca-Cola gėrimas be kofeino",
      "Negaz. COCA-COLA gėrimas", "Kitas produktas" ].each do |name|
      expect(soda.similarity(key(name))).to be_nil
    end
    expect(key("Sausainiai SANTA MARIA su kakava").similarity(key("Sausainiai SANTA MARIA su medumi"))).to be_nil
  end

  it "preserves count, units and contradictory quantities" do
    tea = key("Fuze Tea, 500 ml", package_volume_ml: 500)
    expect(tea.similarity(key("Fuzetea", package_weight_grams: 500))).to be_nil
    expect(tea.similarity(key("Fuzetea 2 × 250 ml", package_volume_ml: 500, package_count: 2))).to be_nil
    expect(tea.equivalent?(key("Fuzetea 1 l", package_volume_ml: 500))).to be(false)
  end
end
