require "rails_helper"

RSpec.describe Users::Recipes::Update do
  let(:user) { create(:user) }
  let!(:recipe) { create(:recipe, user: user, name: "Pizza") }

  def update(id: recipe.id, user_id: user.id, name: "Pasta")
    described_class.for(user: user, user_id: user_id, id: id, attributes: { name: name })
  end

  it "renames the recipe" do
    expect { update }.to change { recipe.reload.name }.from("Pizza").to("Pasta")
  end

  it "returns the renamed recipe" do
    expect(update).to eq(recipe).and have_attributes(name: "Pasta")
  end

  it "also works when the ids come as text, like from a URL" do
    update(id: recipe.id.to_s, user_id: user.id.to_s)
    expect(recipe.reload.name).to eq("Pasta")
  end

  it "raises a validation error and changes nothing when the name is taken" do
    create(:recipe, user: user, name: "Pasta")
    expect { update }.to raise_error(ActiveRecord::RecordInvalid, /Name has already been taken/)
    expect(recipe.reload.name).to eq("Pizza")
  end

  it "raises AccessDenied and changes nothing when user_id is someone else's" do
    expect { update(user_id: create(:user).id) }.to raise_error(Users::Errors::AccessDenied)
    expect(recipe.reload.name).to eq("Pizza")
  end

  it "checks the user id before looking for the recipe" do
    expect { update(user_id: create(:user).id, id: 999_999_999) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "raises RecordNotFound and changes nothing for someone else's recipe" do
    theirs = create(:recipe, name: "Their pizza")
    expect { update(id: theirs.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(theirs.reload.name).to eq("Their pizza")
  end

  it "raises RecordNotFound for a deleted recipe" do
    deleted = create(:recipe, :deleted, user: user)
    expect { update(id: deleted.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for an id that does not exist" do
    expect { update(id: 999_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
