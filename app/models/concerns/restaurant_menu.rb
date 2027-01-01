# frozen_string_literal: true

module RestaurantMenu
  extend ActiveSupport::Concern

  PORTION_NUTRIENTS = %i[calories_per_portion protein_per_portion carbohydrate_per_portion fat_per_portion salt_per_portion].freeze

  included do
    normalizes :restaurant, with: ->(name) { name.squish.presence }
    validates :restaurant, length: { maximum: 80 }, presence: true, if: -> { category == "restaurants" }
    validates(*PORTION_NUTRIENTS, allow_nil: true, numericality: { greater_than_or_equal_to: 0, less_than: 10_000 })
    validate :consistent_menu_label
  end

  def weighed_menu?
    restaurant? && nutrition_source&.fetch("unit", nil) == "g"
  end

  def portion_menu?
    restaurant? && !weighed_menu?
  end

  def estimated_menu?
    restaurant? && (nutrition_source&.key?("components") || nutrition_source&.fetch("estimated", false))
  end

  private

  def consistent_menu_label
    if persisted? && (category_was == "restaurants") != (category == "restaurants")
      errors.add(:category, "Create a separate item to change between portions and measured food")
    end
    if category == "restaurants"
      forbidden = weighed_menu? ? Item::VOLUME_NUTRIENTS + PORTION_NUTRIENTS : Item::LABEL_FIELDS
      if slice(*forbidden).compact.any? || serving_name?
        errors.add(:base, "Use the menu item’s published unit")
      end
    elsif restaurant? || slice(*PORTION_NUTRIENTS).compact.any?
      errors.add(:category, "Choose Restaurants to enter a menu portion")
    end
  end
end
