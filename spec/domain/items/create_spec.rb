require "rails_helper"

RSpec.describe Items::Create do
  let(:creator) { create(:user, :admin) }
  let(:attributes) do
    {
      image_url: "https://example.com/images/apple.png",
      name: "Apple",
      calories_per_100g: 52,
      fat_per_100g: 0.2,
      carbohydrate_per_100g: 14,
      fiber_per_100g: 2.4,
      protein_per_100g: 0.3,
      salt_per_100g: 0
    }
  end

  def create_item(**changes)
    described_class.for(creator: creator, attributes: attributes.merge(changes))
  end

  it "refuses creation outside the controller for a non-admin" do
    creator.update!(admin: false)
    expect { create_item }.to raise_error(Users::Errors::AccessDenied)
    expect(Item.count).to eq(0)
  end

  it "creates the item and returns it" do
    expect { create_item }.to change(Item, :count).by(1)
    expect(Item.last).to have_attributes(
      creator: creator,
      image_url: "https://example.com/images/apple.png",
      name: "Apple",
      calories_per_100g: 52,
      fat_per_100g: 0.2,
      carbohydrate_per_100g: 14,
      fiber_per_100g: 2.4,
      protein_per_100g: 0.3,
      salt_per_100g: 0
    )
  end

  it "returns the saved item" do
    expect(create_item).to be_persisted.and eq(Item.last)
  end

  it "allows no image" do
    expect(create_item(image_url: nil).image_url).to be_nil
  end

  it "raises a validation error when a value is invalid" do
    expect { create_item(calories_per_100g: -1) }
      .to raise_error(ActiveRecord::RecordInvalid, /Calories per 100g must be greater than or equal to 0/)
  end

  it "drops protected fields while retaining unknown and measured values" do
    item = create_item(creator_id: create(:user).id, deleted_at: Time.current, fiber_per_100g: nil)
    expect(item).to have_attributes(creator: creator, deleted_at: nil, fiber_per_100g: nil, salt_per_100g: 0)
  end
end
