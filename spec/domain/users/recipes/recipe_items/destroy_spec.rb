require "rails_helper"

RSpec.describe Users::Recipes::RecipeItems::Destroy do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let!(:recipe_item) { create(:recipe_item, recipe: recipe) }

  def destroy_recipe_item(user_id: user.id, recipe_id: recipe.id, id: recipe_item.id)
    described_class.for(user: user, user_id: user_id, recipe_id: recipe_id, id: id)
  end

  it "removes the recipe item" do
    expect { destroy_recipe_item }.to change(RecipeItem, :count).by(-1)
    expect(RecipeItem.exists?(recipe_item.id)).to be(false)
  end

  it "keeps the recipe and the item" do
    expect { destroy_recipe_item }.not_to change { [ Recipe.count, Item.count ] }
  end

  it "also works when the ids come as text, like from a URL" do
    expect { destroy_recipe_item(user_id: user.id.to_s, recipe_id: recipe.id.to_s, id: recipe_item.id.to_s) }
      .to change(RecipeItem, :count).by(-1)
  end

  it "still works when its item has been deleted" do
    recipe_item.item.update!(deleted_at: Time.current)
    expect { destroy_recipe_item }.to change(RecipeItem, :count).by(-1)
  end

  it "raises AccessDenied and removes nothing for someone else's user id" do
    expect { destroy_recipe_item(user_id: create(:user).id) }.to raise_error(Users::Errors::AccessDenied)
    expect(RecipeItem.exists?(recipe_item.id)).to be(true)
  end

  it "raises RecordNotFound and removes nothing for someone else's recipe" do
    other = create(:recipe_item)
    expect { destroy_recipe_item(recipe_id: other.recipe_id, id: other.id) }
      .to raise_error(ActiveRecord::RecordNotFound)
    expect(RecipeItem.exists?(other.id)).to be(true)
  end

  it "raises RecordNotFound for a recipe item from another of your recipes" do
    other = create(:recipe_item, recipe: create(:recipe, user: user))
    expect { destroy_recipe_item(id: other.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound when your recipe is deleted" do
    recipe.update!(deleted_at: Time.current)
    expect { destroy_recipe_item }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound when it was already removed" do
    destroy_recipe_item
    expect { destroy_recipe_item }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
