# frozen_string_literal: true

class Recipes::Photos
  MAX_INGREDIENTS = 4

  def self.valid_url?(url)
    return false if url.blank?

    uri = URI.parse(url)
    uri.is_a?(URI::HTTPS) && uri.host.present? && uri.userinfo.nil? && uri.port.between?(1, 65_535)
  rescue URI::Error
    false
  end

  def self.for(recipe)
    # Include the alternatives even with a custom photo so a broken link can recover.
    lines = recipe.recipe_items
    lines = lines.preload(:item) unless lines.loaded?
    ingredients = lines.sort_by { |line| [ -(line.grams || line.millilitres), line.id ] }
    urls = ingredients.lazy.reject { |line| line.item.deleted_at? }
      .map { |line| line.item.image_url }
      .select { |url| valid_url?(url) }.uniq.take(MAX_INGREDIENTS).to_a

    { image_url: recipe.image_url, ingredient_image_urls: urls.presence }.compact
  end
end
