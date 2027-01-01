# frozen_string_literal: true

class Users::FavoriteItems::Index
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :page, :per_page, :category, :restaurant, :groceries_only, :search

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    collection = Item.active.groceries_only(groceries_only).where(id: user.favorite_items.select(:item_id))
    matches = ::Items::Search.filter(collection.in_category(category).in_restaurant(restaurant), search)
    favorites = user.favorite_items.eager_load(:item).merge(matches)
    scope = ::Items::Popularity.apply(favorites).order(id: :desc)
    result = Paginate.for(scope: scope, page: page, per_page: per_page)

    ::Items::Category.filters_for(collection).merge(
      favorite_items: result[:records].map { |favorite_item| Users::FavoriteItems::Serialize.for(favorite_item: favorite_item) },
      pagination: result[:pagination]
    )
  end
end
