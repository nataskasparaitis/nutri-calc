class FoodLogEntry < ApplicationRecord
  include GramPrecision

  MAX_GRAMS = 99999.99

  belongs_to :user
  belongs_to :item, optional: true
  belongs_to :recipe, optional: true

  validates :meal, inclusion: { in: %w[breakfast lunch dinner snack] }, allow_nil: true

  validates :millilitres, numericality: { greater_than: 0, less_than_or_equal_to: MAX_GRAMS }, allow_nil: true
  validate :volume_portion, if: :millilitres?
  validates :batch_fraction, numericality: { greater_than: 0, less_than_or_equal_to: 1 }, allow_nil: true
  validate :batch_portion
  validates :grams, unless: -> { millilitres || batch_fraction || portions }, numericality: { greater_than: 0, less_than_or_equal_to: MAX_GRAMS }
  validates :portions, allow_nil: true, numericality: { greater_than: 0, less_than_or_equal_to: MAX_GRAMS }
  validate :restaurant_portion, if: -> { new_record? || will_save_change_to_item_id? || will_save_change_to_portions? }
  validates :eaten_on, presence: true
  validates :item, presence: { message: "must exist" }, if: -> { item_id.present? }
  validates :recipe, presence: { message: "must exist" }, if: -> { recipe_id.present? }

  validate :item_or_recipe_but_not_both
  validate :item_not_deleted, if: :will_save_change_to_item_id?
  validate :recipe_not_deleted, if: :will_save_change_to_recipe_id?
  validate :recipe_belongs_to_user, if: :will_save_change_to_recipe_id?

  attr_accessor :portion_measure

  before_create :capture_nutrition, unless: :nutrition_snapshot?
  before_update :capture_nutrition, if: :new_basis?

  before_create :store_measure, if: :portion_measure
  before_update :store_measure, if: :portion_measure
  after_save :track_missing_nutrition, if: :saved_change_to_nutrition_snapshot?

  def nutrition
    basis = {
      weight: batch_fraction ? 1 : nutrition_snapshot.fetch("weight").to_d,
      totals: nutrition_snapshot.fetch("totals").transform_values { |v| v&.to_d }
    }
    Nutrition::Calculate.portion(basis, batch_fraction || millilitres || portions || grams)
  end

  def store_nutrition(basis, batch = nil)
    self.nutrition_snapshot = {
      "weight" => basis[:weight]&.to_s,
      "totals" => basis[:totals].transform_values { |v| v&.to_s }
    }
    nutrition_snapshot["batch"] = batch.data if batch
    nutrition_snapshot["estimated"] = true if batch ? batch.used_ingredients.any? { |row| row["estimate"] } : item.nutrition_estimate || item.estimated_menu?
  end

  private

  def restaurant_portion
    return if new_record? && nutrition_snapshot? # Duplicating a saved entry retains its original unit.

    if portions.present? != !!item&.portion_menu? || (portions && (grams || millilitres || batch_fraction))
      errors.add(:portions, "Choose portions for restaurant items only")
    end
  end

  def track_missing_nutrition
    Nutrition::DiaryRepair.new([ self ]).call
  end

  def batch_portion
    if batch_fraction && (!recipe || grams || millilitres)
      errors.add(:batch_fraction, "Choose a recipe and one portion measure")
    end
    return unless recipe && grams

    if nutrition_snapshot && (new_record? || !will_save_change_to_recipe_id?) && nutrition_snapshot["weight"].nil?
      errors.add(:grams, "Weigh the batch or choose a fraction")
    end
  end

  def store_measure
    # A whole-batch ingredient edit can also change the weight.
    size = portion_measure[millilitres ? "serving_millilitres" : "serving_grams"]
    portion_measure.delete("servings") unless portion_measure["servings"].to_d * size.to_d == (millilitres || grams)
    nutrition_snapshot["measure"] = portion_measure
  end

  def new_basis?
    will_save_change_to_item_id? || will_save_change_to_recipe_id? || millilitres_in_database.nil? != millilitres.nil?
  end

  def volume_portion
    errors.add(:base, "Choose one portion measure") if grams
    return if new_record? && nutrition_snapshot?
    return unless new_basis?

    errors.add(:millilitres, "requires a volume label") unless item&.volume_label?
  end

  def capture_nutrition
    if recipe
      batch = Nutrition::RecipeBatch.capture(recipe)
      if grams && batch.weight.nil?
        errors.add(:grams, "Weigh the batch or choose a fraction")
        raise ActiveRecord::RecordInvalid, self
      end
      store_nutrition(batch.basis, batch)
    else
      store_nutrition(millilitres ? Nutrition::Calculate.volume(item) : Nutrition::Calculate.for(source: item))
    end
  end

  def item_or_recipe_but_not_both
    if item.nil? && recipe.nil?
      errors.add(:base, :item_or_recipe_missing, message: "Choose an item or a recipe")
    elsif item && recipe
      errors.add(:base, :item_and_recipe, message: "Choose an item or a recipe, not both")
    end
  end

  def item_not_deleted
    errors.add(:item, :deleted, message: "has been deleted") if item&.deleted_at?
  end

  def recipe_not_deleted
    errors.add(:recipe, :deleted, message: "has been deleted") if recipe&.deleted_at?
  end

  def recipe_belongs_to_user
    errors.add(:recipe, :not_owned, message: "must be one of your recipes") if recipe && recipe.user_id != user_id
  end
end
