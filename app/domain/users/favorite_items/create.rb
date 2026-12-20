# frozen_string_literal: true

class Users::FavoriteItems::Create
  include Interactor::Initializer

  initialize_with_keyword_params :user, :user_id, :item_id

  def run
    raise Users::Errors::AccessDenied unless user.id == user_id.to_i

    Item.transaction do
      # Serialize against catalog deletion and duplicate saves of this item.
      item = Item.active.lock.find(item_id)
      user.favorite_items.create!(item: item)
    end
  end
end
