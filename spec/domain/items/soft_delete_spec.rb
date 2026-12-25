require "rails_helper"

RSpec.describe Items::SoftDelete do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, admin: true) }
  let!(:item) { create(:item, creator: user) }

  def soft_delete(id: item.id)
    described_class.for(user: user, id: id)
  end

  it "marks the item as deleted now and keeps the row" do
    freeze_time do
      expect { soft_delete }.not_to change(Item, :count)
      expect(item.reload.deleted_at).to eq(Time.current)
    end
  end

  it "removes only this item's favorites" do
    create_list(:favorite_item, 2, item: item)
    other_favorite = create(:favorite_item)

    expect { soft_delete }.to change(FavoriteItem, :count).by(-2)
    expect(FavoriteItem.exists?(other_favorite.id)).to be(true)
  end

  it "keeps the item in recipes and food logs" do
    create(:recipe_item, item: item)
    create(:food_log_entry, item: item)

    expect { soft_delete }.not_to change { [ RecipeItem.count, FoodLogEntry.count ] }
  end

  it "keeps the item and its favorites when removing favorites fails" do
    create(:favorite_item, item: item)
    allow(FavoriteItem).to receive(:where).and_raise(ActiveRecord::StatementInvalid, "boom")

    expect { soft_delete }.to raise_error(ActiveRecord::StatementInvalid)
    expect(item.reload.deleted_at).to be_nil
  end

  it "raises AccessDenied for someone else's item and changes nothing" do
    user.update!(admin: false)
    other_item = create(:item, creator: create(:user))
    create(:favorite_item, item: other_item)

    expect { soft_delete(id: other_item.id) }.to raise_error(Users::Errors::AccessDenied)
    expect(other_item.reload.deleted_at).to be_nil
    expect(FavoriteItem.where(item: other_item).count).to eq(1)
  end

  it "allows an admin to maintain foods after the original creator leaves" do
    orphan = create(:item, creator: nil)
    expect(soft_delete(id: orphan.id)).to eq(orphan)
  end

  it "raises RecordNotFound for an already deleted item" do
    deleted = create(:item, :deleted, creator: user)
    expect { soft_delete(id: deleted.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for an id that does not exist" do
    expect { soft_delete(id: 999_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
