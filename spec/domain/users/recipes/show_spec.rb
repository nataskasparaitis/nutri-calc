require "rails_helper"

RSpec.describe Users::Recipes::Show do
  let(:user) { create(:user) }

  def show(recipe, user_id: user.id)
    described_class.for(user: user, user_id: user_id, id: recipe.id.to_s)
  end

  it "finds an active recipe by URL id" do
    recipe = create(:recipe, user: user)
    expect(show(recipe, user_id: user.id.to_s)).to eq(recipe)
  end

  it "rejects a different user path" do
    expect { show(create(:recipe), user_id: 0) }.to raise_error(Users::Errors::AccessDenied)
  end

  it "hides deleted and foreign recipes" do
    expect { show(create(:recipe, :deleted, user: user)) }.to raise_error(ActiveRecord::RecordNotFound)
    expect { show(create(:recipe)) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
