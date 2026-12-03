require "rails_helper"

RSpec.describe Users::Recipes::RecipeItems::Show do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let!(:recipe_item) { create(:recipe_item, recipe: recipe) }

  def show(user_id: user.id, recipe_id: recipe.id, id: recipe_item.id)
    described_class.for(user: user, user_id: user_id, recipe_id: recipe_id, id: id)
  end

  it "returns a recipe item from one of your recipes" do
    expect(show).to eq(recipe_item)
  end

  it "also works when the ids come as text, like from a URL" do
    expect(show(user_id: user.id.to_s, recipe_id: recipe.id.to_s, id: recipe_item.id.to_s)).to eq(recipe_item)
  end

  it "still returns it when its item has been deleted" do
    recipe_item.item.update!(deleted_at: Time.current)
    expect(show).to eq(recipe_item)
  end

  it "raises AccessDenied for someone else's user id" do
    expect { show(user_id: create(:user).id) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "raises RecordNotFound for someone else's recipe" do
    other = create(:recipe_item)
    expect { show(recipe_id: other.recipe_id, id: other.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for a recipe item from another of your recipes" do
    other = create(:recipe_item, recipe: create(:recipe, user: user))
    expect { show(id: other.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound when your recipe is deleted" do
    recipe.update!(deleted_at: Time.current)
    expect { show }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for a recipe item id that does not exist" do
    expect { show(id: 999_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
