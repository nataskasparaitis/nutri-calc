require "rails_helper"

RSpec.describe Users::Recipes::SoftDelete do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let!(:recipe) { create(:recipe, user: user) }

  def soft_delete(user_id: user.id, id: recipe.id)
    described_class.for(user: user, user_id: user_id, id: id)
  end

  it "marks the recipe as deleted now and keeps the row" do
    freeze_time do
      expect { soft_delete }.not_to change(Recipe, :count)
      expect(recipe.reload.deleted_at).to eq(Time.current)
    end
  end

  it "returns the deleted recipe" do
    expect(soft_delete).to eq(recipe).and have_attributes(deleted_at: be_present)
  end

  it "keeps the recipe's ingredients and food log entries" do
    create(:recipe_item, recipe: recipe)
    create(:food_log_entry, :for_recipe, user: user, recipe: recipe)
    expect { soft_delete }.not_to change { [ recipe.recipe_items.count, recipe.food_log_entries.count ] }
  end

  it "also works when the ids come as text, like from a URL" do
    soft_delete(user_id: user.id.to_s, id: recipe.id.to_s)
    expect(recipe.reload.deleted_at).to be_present
  end

  it "raises AccessDenied and changes nothing when user_id is someone else's" do
    expect { soft_delete(user_id: create(:user).id) }.to raise_error(Users::Errors::AccessDenied)
    expect(recipe.reload.deleted_at).to be_nil
  end

  it "checks the user id before looking for the recipe" do
    expect { soft_delete(user_id: create(:user).id, id: 999_999_999) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "raises RecordNotFound and changes nothing for someone else's recipe" do
    theirs = create(:recipe)
    expect { soft_delete(id: theirs.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(theirs.reload.deleted_at).to be_nil
  end

  it "raises RecordNotFound and keeps the row for an already deleted recipe" do
    deleted = create(:recipe, :deleted, user: user)
    expect { soft_delete(id: deleted.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(Recipe.exists?(deleted.id)).to be(true)
  end

  it "raises RecordNotFound for an id that does not exist" do
    expect { soft_delete(id: 999_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
