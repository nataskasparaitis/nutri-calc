# frozen_string_literal: true

class FavoriteRecipe < ApplicationRecord
  belongs_to :user
  belongs_to :recipe

  validates :recipe_id, uniqueness: { scope: :user_id }
  validate :accessible_recipe

  private

  def accessible_recipe
    errors.add(:recipe, :invalid) unless recipe && !recipe.deleted_at && (user_id == recipe.user_id || recipe.visibility == "public")
  end
end
