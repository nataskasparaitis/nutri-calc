# frozen_string_literal: true

class Items::Update
  include Interactor::Initializer

  initialize_with_keyword_params :user,
    :id,
    :attributes

  def run
    item = Item.active.find(id)
    raise Users::Errors::AccessDenied unless user.admin?
    item.with_lock do
      item.assign_attributes(attributes)
      item.mark_label_manual if item.changed.intersect?(Item::LABEL_FIELDS.map(&:to_s))
      item.save!
    end
    CatalogPhotoJob.schedule(item)
    item
  end
end
