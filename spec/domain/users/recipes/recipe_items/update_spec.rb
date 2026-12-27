require "rails_helper"

RSpec.describe Users::Recipes::RecipeItems::Update do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let!(:recipe_item) { create(:recipe_item, recipe: recipe, grams: 150) }

  def update_recipe_item(user_id: user.id, recipe_id: recipe.id, id: recipe_item.id, grams: 200)
    described_class.for(user: user, user_id: user_id, recipe_id: recipe_id, id: id, amount: { grams: grams })
  end

  it "changes the grams and returns the recipe item" do
    expect(update_recipe_item).to eq(recipe_item)
    expect(recipe_item.reload.grams).to eq(200)
  end

  it "also works when the values come as text, like from a request" do
    update_recipe_item(user_id: user.id.to_s, recipe_id: recipe.id.to_s, id: recipe_item.id.to_s, grams: "200")
    expect(recipe_item.reload.grams).to eq(200)
  end

  it "still works when its item has been deleted" do
    recipe_item.item.update!(deleted_at: Time.current)
    update_recipe_item
    expect(recipe_item.reload.grams).to eq(200)
  end

  it "raises AccessDenied and changes nothing for someone else's user id" do
    expect { update_recipe_item(user_id: create(:user).id) }.to raise_error(Users::Errors::AccessDenied)
    expect(recipe_item.reload.grams).to eq(150)
  end

  it "raises RecordNotFound for someone else's recipe" do
    other = create(:recipe_item)
    expect { update_recipe_item(recipe_id: other.recipe_id, id: other.id) }
      .to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for a recipe item from another of your recipes" do
    other = create(:recipe_item, recipe: create(:recipe, user: user))
    expect { update_recipe_item(id: other.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound when your recipe is deleted" do
    recipe.update!(deleted_at: Time.current)
    expect { update_recipe_item }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises a validation error and changes nothing for invalid grams" do
    expect { update_recipe_item(grams: 0) }.to raise_error(ActiveRecord::RecordInvalid, /Grams must be greater than 0/)
    expect(recipe_item.reload.grams).to eq(150)
  end
end
