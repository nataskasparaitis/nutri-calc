# frozen_string_literal: true

class Users::Items::Ranked
  include Interactor::Initializer

  initialize_with_keyword_params :user, :frequent, :page, :per_page, :category, :restaurant, :groceries_only, :search

  def run
    usage = user.food_log_entries.where.not(item_id: nil).group(:item_id)
      .select("item_id, MAX(eaten_on) AS last_day, COUNT(*) AS uses_count")
    collection = Item.active.groceries_only(groceries_only).joins("INNER JOIN (#{usage.to_sql}) AS food_usage ON food_usage.item_id = items.id")
    # Keep personal history in its natural order when browsing Everything.
    matches = ::Items::Search.filter(collection.in_category(category).in_restaurant(restaurant), search)
    scope = ::Items::Popularity.apply(matches, rank: category.present?)
    scope = scope.order("food_usage.uses_count DESC") if frequent
    scope = scope.order("food_usage.last_day DESC", id: :desc)
    result = Paginate.for(scope: scope, page: page, per_page: per_page)

    ::Items::Category.filters_for(collection).merge(
      items: result[:records].map { |item| ::Items::Serialize.with_favorites(item) },
      pagination: result[:pagination]
    )
  end
end
