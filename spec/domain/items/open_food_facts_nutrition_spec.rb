require "rails_helper"

RSpec.describe Items::OpenFoodFacts::Nutrition do
  let(:panel) do
    { "source" => "packaging", "preparation" => "as_sold", "per" => "100g", "per_quantity" => 100,
      "per_unit" => "g", "nutrients" => {
        "energy-kcal" => { "unit" => "kcal", "value" => 112, "value_computed" => 114 },
        "fat" => { "unit" => "g", "value" => 0 },
        "carbohydrates" => { "unit" => "g", "value" => 20, "modifier" => "=" },
        "proteins" => { "unit" => "g", "value" => 8 },
        "salt" => { "unit" => "g", "value" => 0.1 },
        "sugars" => { "unit" => "g", "value" => 9 }
      } }
  end

  def read(*sets)
    described_class.read("nutrition" => { "input_sets" => sets })
  end

  it "reads the five declared nutrients, including zeros, from the sole eligible panel" do
    result = read(panel.merge("source" => "estimate"), panel, panel.merge("preparation" => "prepared"))
    expect(result).to eq(nutrition_data_per: "100g", nutriments: {
      "energy-kcal_100g" => 112, "fat_100g" => 0, "carbohydrates_100g" => 20, "proteins_100g" => 8, "salt_100g" => 0.1
    })
  end

  it "never substitutes computed, approximate, incompatible or invalid amounts" do
    fields = {
      "energy-kcal" => { "unit" => "kJ", "value" => 800 },
      "fat" => { "unit" => "g", "value" => 0.5, "modifier" => "<" },
      "carbohydrates" => { "unit" => "g", "value_computed" => 9 },
      "proteins" => { "unit" => "g", "value" => "3" },
      "salt" => { "unit" => "mg", "value" => 75 }
    }
    expect(read(panel.merge("nutrients" => fields))[:nutriments]).to be_empty
    [ -1, Float::INFINITY, Float::NAN ].each do |value|
      fields = { "fat" => { "unit" => "g", "value" => value }, "salt" => false }
      expect(read(panel.merge("nutrients" => fields))[:nutriments]).to be_empty
    end
  end

  it "excludes estimates, preparation, serving, conflicting units and ambiguous panels" do
    [ { "source" => "estimate" }, { "preparation" => "prepared" }, { "per" => "serving" },
      { "per_quantity" => 50 }, { "per_unit" => "ml" }, { "per" => "100oz", "per_unit" => "oz" },
      { "per_unit" => nil }, { "nutrients" => [] } ].each do |change|
      expect(read(panel.merge(change))[:nutriments]).to be_empty
    end
    expect(read(panel, panel.merge("per" => "100ml", "per_unit" => "ml"))[:nutriments]).to be_empty
    expect(read("malformed", nil, {})[:nutriments]).to be_empty
    expect(described_class.read("nutrition" => { "input_sets" => panel })[:nutriments]).to be_empty
    expect(described_class.read("nutrition_data_per" => [])[:nutrition_data_per]).to be_nil
  end

  it "keeps legacy labels without mixing them into new or rejected panels" do
    legacy = { "nutrition_data_per" => "100g", "nutriments" => { "fat_100g" => 6 } }
    product = ->(sets) { legacy.merge("nutrition" => { "input_sets" => sets }) }
    expect(described_class.read(product.call([]))[:nutriments]).to eq("fat_100g" => 6)
    expect(described_class.read(product.call([ panel.merge("source" => "estimate") ]))[:nutriments]).to be_empty
    liquid = panel.merge("per" => "100ml", "per_unit" => "ml", "nutrients" => { "salt" => { "value" => 0, "unit" => "g" } })
    expect(described_class.read(product.call([ liquid ]))).to eq(nutrition_data_per: "100ml", nutriments: { "salt_100g" => 0 })
  end
end
