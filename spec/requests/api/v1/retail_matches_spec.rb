require "rails_helper"

RSpec.describe "Listing identity" do
  let(:store) { create(:store) }
  let!(:bread) { create(:item, name: "Skrudinimo duona TOSTE", package_weight_grams: 500, barcode: "4006381333931") }
  let(:data) { { store_id: store.id, external_id: "1", name: "Sumuštinių TOSTE", package_weight_grams: 500 } }

  before { sign_in_as(create(:user, admin: true)) }

  def match(**changes)
    post "/api/v1/retail/matches", params: data.merge(changes), as: :json
    json.fetch("match")
  end

  it "suggests naming variants but only trusts compatible GTINs" do
    create(:item, name: "Juoda duona", package_weight_grams: 500)
    expect(match["matched_id"]).to be_nil
    expect(match["candidates"].pluck("id")).to eq([ bread.id ])
    expect(match(barcode: "04006381333931")["matched_id"]).to eq(bread.id)
    expect(match(barcode: bread.barcode, package_weight_grams: 400)["conflicts"]).to eq([ "package_weight_grams" ])
  end

  it "ranks the matching package ahead of different sizes without trusting a name alone" do
    31.times do |index|
      create(:item, name: "VILVI varškė #{index}, 250 g", package_weight_grams: 250)
    end
    same = create(:item, name: "Varškė VILVI, 500g", package_weight_grams: 500)
    result = match(name: "VILVI varškė, 0,5 kg")
    expect(result["candidates"].first["id"]).to eq(same.id)
    expect(result["matched_id"]).to be_nil
  end

  it "reopens decisions after identity changes" do
    create(:store_item, item: bread, store: store, original_name: data[:name], external_id: "1")
    expect(match["matched_id"]).to eq(bread.id)
    bread.update!(deleted_at: Time.current)
    expect(match(name: "X", barcode: "123")["conflicts"]).to contain_exactly("identity", "barcode", "deleted")
  end
end
