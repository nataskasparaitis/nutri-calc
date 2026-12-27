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
      if item.changed.intersect?(Item::LABEL_FIELDS.map(&:to_s))
        item.nutrition_source = { status: "manual", unit: item.volume_label? ? "ml" : "g" }
        item.nutrition_estimate = nil
      end
      item.save!
    end
    CatalogPhotoJob.schedule(item)
    item
  end
end
