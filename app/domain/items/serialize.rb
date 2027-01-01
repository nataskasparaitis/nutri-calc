# frozen_string_literal: true

class Items::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :item

  def self.with_favorites(item, source: item)
    count = source.has_attribute?(:favorite_count) ? source.favorite_count : item.favorite_items.count
    self.for(item: item).merge(favorite_count: count, ingredient_version: item.ingredient_version)
  end

  def run
    {
      id: item.id,
      creator_id: item.creator_id,
      image_url: item.image_url,
      category: item.category,
      name: item.name
    }.merge(nutrients).merge(item.package_attributes).merge(item.serving_attributes)
      .merge(item.slice(:restaurant, :menu_url, :menu_note).compact.symbolize_keys)
      .merge({ barcode: item.barcode, nutrition_estimate: item.nutrition_estimate }.compact)
  end

  private

  def nutrients
    if item.restaurant?
      keys = item.weighed_menu? ? Item::NUTRIENTS : Item::PORTION_NUTRIENTS
      panel = keys.index_with { |field| item[field]&.to_f }
      panel[:menu_basis] = "grams" if item.weighed_menu?
      panel[:menu_estimate] = true if item.estimated_menu?
      return panel
    end

    fields = item.volume_label? ? Item::LABEL_FIELDS : Item::NUTRIENTS
    fields.index_with { |field| item.public_send(field)&.to_f }
  end
end
