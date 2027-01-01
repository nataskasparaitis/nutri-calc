# frozen_string_literal: true

class Items::Create
  include Interactor::Initializer

  FIELDS = [ :name, :category, :image_url, :serving_name, :serving_grams, :serving_millilitres,
    :additional_servings, :barcode, :restaurant, *HasPackage::FIELDS, *Item::LABEL_FIELDS, *Item::PORTION_NUTRIENTS ].freeze

  initialize_with_keyword_params :creator, :attributes

  def run
    raise Users::Errors::AccessDenied unless creator.admin?

    item = creator.created_items.build(attributes.slice(*FIELDS))
    item.mark_label_manual if item.slice(*Item::LABEL_FIELDS, *Item::PORTION_NUTRIENTS).compact.any?
    item.save!
    CatalogPhotoJob.schedule(item)
    item
  end
end
