# frozen_string_literal: true

class Items::Index
  include Interactor::Initializer

  initialize_with_keyword_params :page, :per_page, :search, :category, :restaurant, :groceries_only

  def run
    collection = Item.active.groceries_only(groceries_only)
    scope = Items::Search.filter(collection.in_category(category).in_restaurant(restaurant), search)

    result = Paginate.for(
      scope: Items::Popularity.apply(scope).order(:name, :id),
      page: page,
      per_page: per_page
    )

    # Public grocery departments are fixed. Only the optional menus and Other need a lookup.
    filters = Items::Category.filters_for(collection.where(category: %w[restaurants other]))
    filters.except(:available_categories).merge(
      items: result[:records].map { |item| Items::Serialize.with_favorites(item) },
      pagination: result[:pagination]
    )
  end
end
