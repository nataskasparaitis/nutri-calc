# frozen_string_literal: true

class Users::FavoriteItems::Index
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :page, :per_page

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    scope = user.favorite_items.eager_load(:item).merge(Item.active).order(id: :desc)
    result = Paginate.for(scope: scope, page: page, per_page: per_page)

    {
      favorite_items: result[:records].map { |favorite_item| Users::FavoriteItems::Serialize.for(favorite_item: favorite_item) },
      pagination: result[:pagination]
    }
  end
end
