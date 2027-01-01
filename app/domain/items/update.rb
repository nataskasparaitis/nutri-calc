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
      previous_unit = item.serving_unit
      item.assign_attributes(attributes)
      if !attributes.key?(:additional_servings) && (!item.serving_name || item.serving_unit != previous_unit)
        item.additional_servings = nil
      end
      item.mark_label_manual if item.changed.intersect?((Item::LABEL_FIELDS + Item::PORTION_NUTRIENTS).map(&:to_s))
      item.save!
    end
    CatalogPhotoJob.schedule(item)
    item
  end
end
