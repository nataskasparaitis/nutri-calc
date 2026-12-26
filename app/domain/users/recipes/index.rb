# frozen_string_literal: true

class Users::Recipes::Index
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :page, :per_page, :category

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    collection = user.recipes.active
    scope = collection.in_category(category).preload(recipe_items: :item).order(:name, :id)
    result = Paginate.for(scope: scope, page: page, per_page: per_page)

    {
      available_categories: collection.available_categories,
      recipes: result[:records].map { |recipe| Users::Recipes::Serialize.for(recipe: recipe) },
      pagination: result[:pagination]
    }
  end
end
