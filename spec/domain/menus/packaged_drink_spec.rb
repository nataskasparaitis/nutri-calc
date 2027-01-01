# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::PackagedDrink do
  it "scales the exact Lithuanian variant to the bottle or can" do
    panel, ml, url = described_class.match("Coca-Cola Zero PET", "0,5 l")
    expect(panel).to include(calories_per_portion: 1, carbohydrate_per_portion: 0, salt_per_portion: 0.1)
    expect(ml).to eq(500)
    expect(url).to end_with("/coca-cola-zero")
    expect(described_class.match("Red Bull Coconut Berry", "250 ml").first).to include(calories_per_portion: 112.5)
  end

  it "does not substitute a different size, an infusion, or an ambiguous flavour" do
    expect(described_class.match("Sprite PET", "400 ml")).to be_nil
    expect(described_class.match("Sprite PET", "500.5 ml")).to be_nil
    expect(described_class.match("Red Bull Coconut Berry infusion", "250 ml")).to be_nil
    expect(described_class.match("Fanta PET", "500 ml")).to be_nil
  end
end
