# frozen_string_literal: true

class Recipes::Popular
  def call
    scope = Recipe.published
    counts = FavoriteRecipe.select("recipe_id, COUNT(DISTINCT user_id) AS favorites").group(:recipe_id)
    scope.joins("LEFT JOIN (#{counts.to_sql}) AS votes ON votes.recipe_id = recipes.id")
      .select("recipes.*, COALESCE(votes.favorites, 0) AS favorite_count")
      .order(Arel.sql("favorite_count DESC, recipes.id ASC"))
  end
end
