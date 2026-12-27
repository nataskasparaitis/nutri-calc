# frozen_string_literal: true

class Items::Update
  include Interactor::Initializer

  initialize_with_keyword_params :user,
    :id,
    :attributes

  def run
    item = Item.active.find(id)
    raise Users::Errors::AccessDenied unless user.admin?
    item.update!(attributes)
    CatalogPhotoJob.schedule(item)
    item
  end
end
