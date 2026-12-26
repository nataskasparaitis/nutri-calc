# frozen_string_literal: true

class Items::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :item

  def run
    {
      id: item.id,
      creator_id: item.creator_id,
      image_url: item.image_url,
      category: item.category,
      name: item.name
    }.merge(nutrients).merge(item.package_attributes).merge(item.serving_attributes)
      .merge({ barcode: item.barcode, nutrition_estimate: item.nutrition_estimate }.compact)
  end

  private

  def nutrients
    fields = item.volume_label? ? Item::LABEL_FIELDS : Item::NUTRIENTS
    fields.index_with { |field| item.public_send(field)&.to_f }
  end
end
