# frozen_string_literal: true

class Items::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :item

  def run
    {
      id: item.id,
      creator_id: item.creator_id,
      image_url: item.image_url,
      name: item.name,
      calories_per_100g: item.calories_per_100g.to_f,
      fat_per_100g: item.fat_per_100g.to_f,
      carbohydrate_per_100g: item.carbohydrate_per_100g.to_f,
      fiber_per_100g: item.fiber_per_100g.to_f,
      protein_per_100g: item.protein_per_100g.to_f,
      salt_per_100g: item.salt_per_100g.to_f
    }.merge(item.package_attributes).merge(item.serving_attributes).merge({ barcode: item.barcode }.compact)
  end
end
