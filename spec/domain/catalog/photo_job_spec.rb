require "rails_helper"

RSpec.describe CatalogPhotoJob do
  let(:admin) { create(:user, admin: true) }
  let(:url) { "https://cdn.barbora.lt/products/tin.png" }

  it "queues only changed store photos and rechecks the current URL at execution" do
    item = nil
    expect do
      item = Items::Create.for(creator: admin, attributes: { name: "Peas", image_url: url })
    end.to have_enqueued_job(described_class)
    expect do
      Items::Update.for(user: admin, id: item.id, attributes: { image_url: url, name: "Green peas" })
    end.not_to have_enqueued_job(described_class)

    new_url = "https://cdn.barbora.lt/products/new.png"
    expect do
      Items::Update.for(user: admin, id: item.id, attributes: { image_url: new_url })
    end.to have_enqueued_job(described_class).with(item.id)
    expect_any_instance_of(Catalog::Photos).to receive(:fetch).with(new_url)
    described_class.perform_now(item.id)
  end

  it "skips a retired food without contacting the retailer" do
    item = create(:item, :deleted, image_url: url)
    expect_any_instance_of(Retail::Client).not_to receive(:download)
    described_class.perform_now(item.id)
  end
end
