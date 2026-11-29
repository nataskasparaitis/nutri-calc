require "rails_helper"

RSpec.describe Items::Show do
  let!(:item) { create(:item) }

  def show(id: item.id)
    described_class.for(id: id)
  end

  it "returns the item" do
    expect(show).to eq(item)
  end

  it "also works when the id comes as text, like from a URL" do
    expect(show(id: item.id.to_s)).to eq(item)
  end

  it "raises RecordNotFound for a deleted item" do
    deleted = create(:item, :deleted)
    expect { show(id: deleted.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for an id that does not exist" do
    expect { show(id: 999_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
