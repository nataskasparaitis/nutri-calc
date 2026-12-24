require "rails_helper"

RSpec.describe Pricing::UnitPrice do
  def rates(**size)
    described_class.for(StoreItem.new(size), total_cents: 398, packs: 2)
  end

  it "distinguishes different bread weights and the per-kilogram basis of loose produce" do
    expect(rates(package_weight_grams: 400)).to eq(kg: 4.98)
    expect(rates(package_weight_grams: 500)).to eq(kg: 3.98)
    expect(rates(package_weight_grams: 1000)).to eq(kg: 1.99)
  end

  it "keeps two one-litre bottles separate from mass and omits unverified quantities" do
    expect(rates(package_volume_ml: 2000, package_count: 2)).to eq(litre: 1.0, piece: 1.0)
    expect(rates).to eq({})
  end
end
