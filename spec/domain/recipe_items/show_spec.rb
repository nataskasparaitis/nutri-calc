require "rails_helper"

RSpec.describe RecipeItems::Show do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let!(:recipe_item) { create(:recipe_item, recipe: recipe) }

  def show(id: recipe_item.id)
    described_class.for(user: user, id: id)
  end

  it "returns a recipe item from one of your recipes" do
    expect(show).to eq(recipe_item)
  end

  it "also works when the id comes as text, like from a URL" do
    expect(show(id: recipe_item.id.to_s)).to eq(recipe_item)
  end

  it "still returns it when its item has been deleted" do
    recipe_item.item.update!(deleted_at: Time.current)
    expect(show).to eq(recipe_item)
  end

  it "raises RecordNotFound for a recipe item in someone else's recipe" do
    other = create(:recipe_item)
    expect { show(id: other.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound when your recipe is deleted" do
    recipe.update!(deleted_at: Time.current)
    expect { show }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound for an id that does not exist" do
    expect { show(id: 999_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
