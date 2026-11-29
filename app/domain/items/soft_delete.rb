# frozen_string_literal: true

class Items::SoftDelete
  include Interactor::Initializer

  initialize_with_keyword_params :user, :id

  def run
    item = Item.active.find(id)
    raise Users::Errors::AccessDenied unless user.id == item.creator_id

    Item.transaction do
      item.update!(deleted_at: Time.current)
      FavoriteItem.where(item_id: item.id).delete_all
    end
    item
  end
end
