# frozen_string_literal: true

class Users::FoodLogEntries::Index
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :page, :per_page, :eaten_on

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    scope = user.food_log_entries.preload(:item, recipe: { recipe_items: :item }).order(eaten_on: :desc, id: :desc)
    scope = scope.where(eaten_on: eaten_on) if eaten_on
    result = Paginate.for(scope: scope, page: page, per_page: per_page)

    {
      food_log_entries: result[:records].map { |entry| Users::FoodLogEntries::Serialize.for(entry: entry) },
      pagination: result[:pagination]
    }
  end
end
