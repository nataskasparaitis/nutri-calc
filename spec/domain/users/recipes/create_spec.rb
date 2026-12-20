require "rails_helper"

RSpec.describe Users::Recipes::Create do
  let(:user) { create(:user) }

  def create_recipe(user_id: user.id, name: "Pizza")
    described_class.for(user: user, user_id: user_id, attributes: { name: name })
  end

  it "creates the recipe for the user and returns it" do
    recipe = nil
    expect { recipe = create_recipe }.to change(user.recipes, :count).by(1)
    expect(recipe).to be_persisted.and have_attributes(user_id: user.id, name: "Pizza")
  end

  it "raises AccessDenied and creates nothing for someone else's id" do
    other_user = create(:user)
    expect { create_recipe(user_id: other_user.id) }.to raise_error(Users::Errors::AccessDenied)
    expect(Recipe.count).to eq(0)
  end

  it "raises a validation error when the user already has a recipe with that name" do
    create(:recipe, user: user, name: "Pizza")
    expect { create_recipe }.to raise_error(ActiveRecord::RecordInvalid, /Name has already been taken/)
  end

  it "allows the name of a deleted recipe" do
    create(:recipe, :deleted, user: user, name: "Pizza")
    expect { create_recipe }.to change(Recipe, :count).by(1)
  end
end
