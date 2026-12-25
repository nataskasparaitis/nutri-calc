require "rails_helper"

RSpec.describe Retail::ProductKey do
  def key(name, weight, count = nil)
    described_class.for(name, package_weight_grams: weight, package_count: count)
  end

  it "recognizes reordered names, punctuation, decimals and equivalent weights" do
    expect(key("Varškė „DVARO“, 0,5 %, 0,5 kg", 500)).to eq(key("DVARO varškė 0.5%, 500g", 500))
    expect(key("Duona 500 g", 500)).to eq(key("Duona", 500))
  end

  it "keeps important differences and unknown or contradictory quantities apart" do
    original = key("Varškė DVARO 5%, 500 g", 500)
    expect(original).not_to eq(key("Varškė DVARO 0.5%, 500 g", 500))
    expect(original).not_to eq(key("Varškė DVARO 5%, 250 g", 250))
    expect(original).not_to eq(key("Varškė DVARO 5%, 2 × 250 g", 500, 2))
    expect(original).not_to eq(key("Varškė DVARO 5%, 250 g", 500))
    expect(original).not_to eq(key("Varškė DVARO 5% su braškėmis, 500 g", 500))
    expect(original).not_to eq(key("Varškė DVARO 5%, 500 g", nil))
    expect(described_class.for("Soup", package_volume_ml: 500)).not_to eq(key("Soup", 500))
  end
end
