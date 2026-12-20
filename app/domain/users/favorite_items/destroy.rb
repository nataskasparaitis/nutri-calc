# frozen_string_literal: true

class Users::FavoriteItems::Destroy
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    user.favorite_items.find(id).destroy!
  end
end
