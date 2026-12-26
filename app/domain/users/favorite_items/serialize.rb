# frozen_string_literal: true

class Users::FavoriteItems::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :favorite_item

  def run
    {
      id: favorite_item.id,
      item: Items::Serialize.with_favorites(favorite_item.item, source: favorite_item)
    }
  end
end
