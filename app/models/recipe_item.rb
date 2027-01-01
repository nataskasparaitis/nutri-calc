class RecipeItem < ApplicationRecord
  include GramPrecision

  MAX_GRAMS = 99999.99

  belongs_to :recipe
  belongs_to :item

  validates :millilitres, allow_nil: true, numericality: { greater_than: 0, less_than_or_equal_to: MAX_GRAMS }
  validate :usable_volume, if: :millilitres?
  validates :grams, unless: :millilitres?, numericality: { greater_than: 0, less_than_or_equal_to: MAX_GRAMS }
  validates :item_id, uniqueness: { scope: :recipe_id, message: "is already in this recipe" }

  validate :item_not_deleted, if: :will_save_change_to_item_id?
  validate :recipe_not_deleted, if: :will_save_change_to_recipe_id?

  def amount
    { grams: grams&.to_f, millilitres: millilitres&.to_f, measure: measure }.compact
  end

  private

  def usable_volume
    errors.add(:base, "Choose one ingredient measure") if grams
    errors.add(:millilitres, "requires a volume label") unless item&.volume_label?
  end

  def item_not_deleted
    errors.add(:item, "requires a measured ingredient") if item&.restaurant?
    errors.add(:item, :deleted, message: "has been deleted") if item&.deleted_at?
  end

  def recipe_not_deleted
    errors.add(:recipe, :deleted, message: "has been deleted") if recipe&.deleted_at?
  end
end
