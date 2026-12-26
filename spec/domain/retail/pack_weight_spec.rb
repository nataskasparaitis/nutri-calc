require "rails_helper"

RSpec.describe Retail::PackWeight do
  it "reads package weight independently of the volume used for comparison pricing" do
    expect(described_class.read("PASAKA, 67 g", 90)).to eq(package_weight_grams: 67)
    expect(described_class.read("Toffee, 0,2 kg", 200)).to eq(package_weight_grams: 200)
    expect(described_class.read("Ledai, 80 ml / 58 g", 80)).to eq(package_weight_grams: 58)
    expect(described_class.read("Ledai, 80 ml / 58 g", 85)).to eq({})
    expect(described_class.read("Sauce, 200 g", nil)).to eq({})
  end

  it "skips multipacks, ranges, ambiguous measurements and invalid quantities" do
    [ "Sauce", "200 g", "Ice 4 x 100 g", "Ice 4x0,5 kg", "Olives 300g/175g", "Olives 300 g / 175 g",
      "Ice, 50– 100 g", "Ice 0 g", "Ice 20000 kg", "Ice 45 ml 90 g" ].each do |name|
      expect(described_class.read(name, 100)).to eq({}), name
    end
  end
end
