# frozen_string_literal: true

class Recipes::Popular
  def call(params)
    scope = Recipe.published.in_category(params.permit(:category)[:category])
    if params[:search].present?
      pattern = Sanitize::SearchPattern.for(params.expect(:search))
      scope = scope.where("recipes.name LIKE :text OR recipes.description LIKE :text", text: pattern)
    end
    scope = with_items(scope, params.expect(:item_ids)) if params.key?(:item_ids)
    scope = Recipes::NutrientFilter.apply(scope, params)
    counts = FavoriteRecipe.select("recipe_id, COUNT(DISTINCT user_id) AS favorites").group(:recipe_id)
    scope.joins("LEFT JOIN (#{counts.to_sql}) AS votes ON votes.recipe_id = recipes.id")
      .select("recipes.*, COALESCE(votes.favorites, 0) AS favorite_count")
      .order(Arel.sql("favorite_count DESC, recipes.id ASC"))
  end

  private

  def with_items(scope, input)
    ids = input.to_s.split(",", -1).uniq
    unless ids.size.between?(1, 50) && ids.all? { |id| id.match?(/\A[1-9]\d{0,17}\z/) }
      raise ActionController::ParameterMissing, :item_ids
    end

    matching = RecipeItem.where(item_id: ids).group(:recipe_id).having("COUNT(DISTINCT item_id) = ?", ids.size)
    scope.where(id: matching.select(:recipe_id))
  end
end
