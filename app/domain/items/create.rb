# frozen_string_literal: true

class Items::Create
  include Interactor::Initializer

  initialize_with_keyword_params :creator, :options,
    :image_url,
    :name,
    :calories_per_100g,
    :fat_per_100g,
    :carbohydrate_per_100g,
    :fiber_per_100g,
    :protein_per_100g,
    :salt_per_100g

  def run
    raise Users::Errors::AccessDenied unless creator.admin?

    Item.create!(
      **options.slice(:serving_name, :serving_grams, :barcode, *HasPackage::FIELDS),
      creator_id: creator.id,
      image_url: image_url,
      name: name,
      calories_per_100g: calories_per_100g,
      fat_per_100g: fat_per_100g,
      carbohydrate_per_100g: carbohydrate_per_100g,
      fiber_per_100g: fiber_per_100g,
      protein_per_100g: protein_per_100g,
      salt_per_100g: salt_per_100g
    )
  end
end
