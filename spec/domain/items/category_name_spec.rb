require "rails_helper"

RSpec.describe Items::CategoryName do
  it "prioritizes the food over an ingredient or serving suggestion" do
    {
      "Jogurtas su persikais ir dribsniais" => "dairy",
      "Glaistytas varškės sūrelis su šokoladu" => "dairy",
      "Karštai rūkytos dešrelės su sūriu" => "meat_fish",
      "Plėšomos sūrio dešrelės" => "dairy",
      "Sumuštinių duona" => "bakery",
      "Nealk. alus" => "alcohol",
      "Alcohol-free gin" => "alcohol",
      "Non-alcoholic lager" => "alcohol",
      "Vynas be alkoholio" => "alcohol",
      "Gazuotas vanduo" => "drinks",
      "Saldainiai PAUKŠČIŲ PIENAS" => "snacks",
      "Alaus kokteilis" => "alcohol",
      "Avižų gėrimas" => "plant_based",
      "Atšaldyta vištienos filė" => "meat_fish",
      "Užšaldyta vištienos filė" => "frozen",
      "Suktinukai su pievagrybiais (šaldyti)" => "frozen",
      "Sušaldytos braškės" => "frozen",
      "Obuolių, mėlynių ir bananų tyrelė" => "baby"
    }.each { |name, category| expect(described_class.for(name)).to eq(category), name }
  end

  it "does not publish an animal feed listing with a food label" do
    store = Store.find_or_create_by!(source: "rimi", area: "")
    url = "https://www.rimi.lt/e-parduotuve/lt/produktai/test/p/123"
    offer = { name: "Kramtalai PEDIGREE", source_url: url, external_id: "123", calories_per_100g: 80 }

    expect(Catalog::Reader.new(store).read(url: url, external_id: "123", offer: offer)).to be_nil
  end

  it "keeps pet foods out of human food departments without excluding similar brands" do
    expect(described_class.for("Dešrelės PEDIGREE RANCHOS")).to eq("other")
    expect(described_class.for("Ėdalas su jautiena")).to eq("other")
    expect(described_class.for("Kreminis skanėstas su lašiša DREAMIES")).to eq("other")
    expect(described_class.for("Padažas FELIX PESTO")).to eq("pantry")
    expect(described_class.for("Šokolado plytelė KITKAT")).to eq("snacks")
  end
end
