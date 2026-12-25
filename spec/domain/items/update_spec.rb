require "rails_helper"

RSpec.describe Items::Update do
  let(:user) { create(:user, admin: true) }
  let!(:item) { create(:item, creator: user, name: "Apple", calories_per_100g: 52) }

  def update(id: item.id, **attributes)
    described_class.for(user: user, id: id, attributes: attributes)
  end

  def saved_values(item)
    item.reload.attributes.except("updated_at")
  end

  it "changes only the given fields" do
    expect { update(name: "Green apple") }
      .to change { saved_values(item) }
      .to(saved_values(item).merge("name" => "Green apple"))
  end

  it "returns the updated item" do
    expect(update(calories_per_100g: 60)).to eq(item).and have_attributes(calories_per_100g: 60)
  end

  it "changes nothing when no fields are given" do
    expect { update }.not_to change { saved_values(item) }
  end

  it "raises a validation error and saves nothing when a value is invalid" do
    expect { update(name: "Green apple", calories_per_100g: -1) }.to raise_error(ActiveRecord::RecordInvalid)
    expect(item.reload.name).to eq("Apple")
  end

  it "raises AccessDenied for someone else's item" do
    user.update!(admin: false)
    other_item = create(:item, creator: create(:user))
    expect { update(name: "Mine now", id: other_item.id) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "allows an admin to maintain foods after the original creator leaves" do
    orphan = create(:item, creator: nil)
    expect(update(id: orphan.id, name: "Pear")).to eq(orphan)
  end

  it "raises RecordNotFound for a deleted item" do
    deleted = create(:item, :deleted, creator: user)
    expect { update(name: "Back again", id: deleted.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for an id that does not exist" do
    expect { update(name: "Ghost", id: 999_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
