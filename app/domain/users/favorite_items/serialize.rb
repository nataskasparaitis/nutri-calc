# frozen_string_literal: true

class Users::FavoriteItems::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :favorite_item

  def run
    {
      id: favorite_item.id,
      item: Items::Serialize.for(item: favorite_item.item)
    }
  end
end
