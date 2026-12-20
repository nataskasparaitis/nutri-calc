# frozen_string_literal: true

class FavoriteRecipe < ApplicationRecord
  belongs_to :user
  belongs_to :recipe

  validates :recipe_id, uniqueness: { scope: :user_id }
  validate :owned_recipe

  private

  def owned_recipe
    errors.add(:recipe, :invalid) unless recipe && user_id == recipe.user_id
  end
end
