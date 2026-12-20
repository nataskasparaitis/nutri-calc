# frozen_string_literal: true

class Users::FavoriteItems::Show
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    user.favorite_items.joins(:item).merge(Item.active).find(id)
  end
end
