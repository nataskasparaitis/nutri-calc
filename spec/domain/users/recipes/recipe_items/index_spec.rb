require "rails_helper"

RSpec.describe Users::Recipes::RecipeItems::Index do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }

  def index(user_id: user.id, recipe_id: recipe.id, page: nil, per_page: nil)
    described_class.for(user: user, user_id: user_id, recipe_id: recipe_id, page: page, per_page: per_page, item_id: nil)
  end

  def serialize(recipe_item)
    Users::Recipes::RecipeItems::Serialize.for(recipe_item: recipe_item)
  end

  it "returns the recipe's items in the order they were added, with pagination" do
    first = create(:recipe_item, recipe: recipe)
    second = create(:recipe_item, recipe: recipe)

    expect(index).to eq(
      recipe_items: [ serialize(first), serialize(second) ],
      pagination: { current_page: 1, total_pages: 1, total_entries: 2, per_page: Paginate::DEFAULT_PER_PAGE }
    )
  end

  it "leaves out items from your other recipes" do
    mine = create(:recipe_item, recipe: recipe)
    create(:recipe_item, recipe: create(:recipe, user: user))
    expect(index[:recipe_items]).to eq([ serialize(mine) ])
  end

  it "keeps items that have since been deleted" do
    recipe_item = create(:recipe_item, recipe: recipe)
    recipe_item.item.update!(deleted_at: Time.current)
    expect(index[:recipe_items].pluck(:id)).to eq([ recipe_item.id ])
  end

  it "returns an empty list for a recipe without items" do
    expect(index).to eq(
      recipe_items: [],
      pagination: { current_page: 1, total_pages: 0, total_entries: 0, per_page: Paginate::DEFAULT_PER_PAGE }
    )
  end

  it "returns the requested page" do
    recipe_items = create_list(:recipe_item, 3, recipe: recipe)
    result = index(page: 2, per_page: 2)
    expect(result[:recipe_items].pluck(:id)).to eq([ recipe_items.last.id ])
    expect(result[:pagination]).to eq(current_page: 2, total_pages: 2, total_entries: 3, per_page: 2)
  end

  it "also works when the ids come as text, like from a URL" do
    create(:recipe_item, recipe: recipe)
    expect(index(user_id: user.id.to_s, recipe_id: recipe.id.to_s)[:recipe_items].size).to eq(1)
  end

  it "raises AccessDenied for someone else's user id" do
    expect { index(user_id: create(:user).id) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "raises RecordNotFound for someone else's recipe" do
    expect { index(recipe_id: create(:recipe).id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "raises RecordNotFound when your recipe is deleted" do
    recipe.update!(deleted_at: Time.current)
    expect { index }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
