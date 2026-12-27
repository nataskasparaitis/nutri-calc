require "rails_helper"

RSpec.describe Users::Recipes::RecipeItems::Create do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let(:item) { create(:item) }

  def create_recipe_item(user_id: user.id, recipe_id: recipe.id, item_id: item.id, grams: 150)
    described_class.for(user: user, user_id: user_id, recipe_id: recipe_id, item_id: item_id, amount: { grams: grams })
  end

  it "adds the item to the recipe and returns it" do
    recipe_item = nil
    expect { recipe_item = create_recipe_item }.to change(recipe.recipe_items, :count).by(1)
    expect(recipe_item).to be_persisted.and have_attributes(recipe_id: recipe.id, item_id: item.id, grams: 150)
  end

  it "also works when the values come as text, like from a request" do
    expect(create_recipe_item(user_id: user.id.to_s, recipe_id: recipe.id.to_s, item_id: item.id.to_s, grams: "150"))
      .to be_persisted
  end

  it "raises AccessDenied and creates nothing for someone else's user id" do
    expect { create_recipe_item(user_id: create(:user).id) }.to raise_error(Users::Errors::AccessDenied)
    expect(RecipeItem.count).to eq(0)
  end

  it "raises RecordNotFound and creates nothing for someone else's recipe" do
    other_recipe = create(:recipe)
    expect { create_recipe_item(recipe_id: other_recipe.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(RecipeItem.count).to eq(0)
  end

  it "raises RecordNotFound for a deleted recipe" do
    recipe.update!(deleted_at: Time.current)
    expect { create_recipe_item }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises a validation error when the item is already in the recipe" do
    create_recipe_item
    expect { create_recipe_item }.to raise_error(ActiveRecord::RecordInvalid, /Item is already in this recipe/)
  end

  it "raises a validation error and creates nothing for a deleted item" do
    item.update!(deleted_at: Time.current)
    expect { create_recipe_item }.to raise_error(ActiveRecord::RecordInvalid, /Item has been deleted/)
    expect(RecipeItem.count).to eq(0)
  end

  it "raises a validation error and creates nothing for an item that does not exist" do
    expect { create_recipe_item(item_id: 999_999_999) }.to raise_error(ActiveRecord::RecordInvalid, /Item must exist/)
    expect(RecipeItem.count).to eq(0)
  end
end
