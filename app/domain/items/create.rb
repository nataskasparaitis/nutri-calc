# frozen_string_literal: true

class Items::Create
  include Interactor::Initializer

  FIELDS = [ :name, :category, :image_url, :serving_name, :serving_grams, :additional_servings, :barcode, *HasPackage::FIELDS, *Item::LABEL_FIELDS ].freeze

  initialize_with_keyword_params :creator, :attributes

  def run
    raise Users::Errors::AccessDenied unless creator.admin?

    item = creator.created_items.create!(attributes.slice(*FIELDS))
    CatalogPhotoJob.schedule(item)
    item
  end
end
