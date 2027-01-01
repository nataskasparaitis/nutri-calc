class Item < ApplicationRecord
  include HasServing
  include HasPackage
  include RestaurantMenu

  NAME_MAX_LENGTH = 191
  IMAGE_URL_MAX_LENGTH = 2048
  MAX_CALORIES_PER_100G = 999.99
  GRAMS_PER_100G = %i[fat_per_100g carbohydrate_per_100g protein_per_100g salt_per_100g].freeze

  NUTRIENTS = [ :calories_per_100g, *GRAMS_PER_100G ].freeze

  VOLUME_NUTRIENTS = NUTRIENTS.map { |key| key.to_s.sub("100g", "100ml").to_sym }.freeze
  LABEL_FIELDS = (NUTRIENTS + VOLUME_NUTRIENTS).freeze

  belongs_to :creator, class_name: "User", optional: true, inverse_of: :created_items

  has_many :store_items
  has_many :recipe_items
  has_many :favorite_items
  has_many :food_log_entries

  before_validation :assign_category, on: :create
  validates :category, inclusion: { in: Items::Category::ALL }

  scope :in_category, ->(category) { where(category: category) if category.present? }
  scope :in_restaurant, ->(restaurant) { where(restaurant: restaurant) if restaurant.present? }
  scope :groceries_only, ->(exclude_menus) { where(restaurant: nil) if exclude_menus }
  scope :active, -> { where(deleted_at: nil) }

  normalizes :name, with: ->(name) { Sanitize::Text.for(name) }
  normalizes :image_url, with: ->(url) { url.strip.presence }

  validate :compatible_listings, on: :update
  validate :valid_barcode, unless: -> { barcode.nil? }

  validates :name,
    presence: true,
    length: { maximum: NAME_MAX_LENGTH },
    uniqueness: { conditions: -> { active } }

  validates :image_url,
    length: { maximum: IMAGE_URL_MAX_LENGTH },
    allow_nil: true
  validate :usable_photo, if: :will_save_change_to_image_url?

  validates :calories_per_100g, :calories_per_100ml, allow_nil: true, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_CALORIES_PER_100G }
  validates(*GRAMS_PER_100G, *VOLUME_NUTRIENTS.drop(1), allow_nil: true, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 })

  validate :distinct_serving_names, if: :additional_servings?
  validates :serving_millilitres, numericality: { greater_than: 0, less_than_or_equal_to: 99_999.99 }, allow_nil: true
  validate :serving_matches_label
  validate :one_label_basis
  before_save :clear_estimate, if: :nutrition_estimate?
  after_update :schedule_diary_repair, if: :label_changed?

  def serving_key
    serving_millilitres ? :serving_millilitres : super
  end

  def serving_unit
    serving_millilitres ? "millilitres" : "grams"
  end

  def serving_sizes
    return [] unless self[serving_key]

    [ { "name" => serving_name, serving_unit => self[serving_key].to_f }, *additional_servings ]
  end

  def serving_attributes
    return super unless additional_servings?

    super.merge(serving_sizes: serving_sizes)
  end

  def ingredient_version
    # Catalog imports can change a label within the same timestamp tick.
    sizes = Array(additional_servings).map { |size| [ size.fetch("name"), size.fetch(serving_unit) ] }
    version = [ id, name, *LABEL_FIELDS.map { |field| self[field] }, package_attributes,
      serving_name, serving_grams, sizes, nutrition_estimate&.sort ]
    version << serving_millilitres if serving_millilitres
    Digest::SHA256.hexdigest(version.to_json)
  end

  def serving_amount(name)
    size = serving_sizes.find { |row| row.fetch("name") == name }
    size&.fetch(serving_unit)&.to_d
  end

  def mark_label_manual
    self.menu_note = nil if restaurant?
    unit = portion_menu? ? "portion" : (volume_label? ? "ml" : "g")
    self.nutrition_source = { status: "manual", unit: unit }
    self.nutrition_estimate = nil
  end

  def protected_label?
    nutrition_source && %w[manual verified].include?(nutrition_source["status"])
  end

  def volume_label?
    return false if restaurant?
    return true if VOLUME_NUTRIENTS.any? { |key| self[key] }

    (serving_millilitres.present? || (package_volume_ml.present? && package_weight_grams.nil?)) &&
      NUTRIENTS.none? { |key| self[key] }
  end

  private

  def serving_matches_label
    # Older recipes can use a weighed serving of a drink. A volume serving
    # requires a volume label so it never treats a millilitre as a gram.
    if serving_millilitres && (!volume_label? || serving_grams)
      errors.add(:serving_sizes, "Use millilitre servings with a volume label only")
    end
  end

  def label_changed?
    saved_changes.keys.intersect?((LABEL_FIELDS + PORTION_NUTRIENTS).map(&:to_s) + [ "nutrition_estimate" ])
  end

  def schedule_diary_repair
    # A later save in this transaction can replace saved_changes. Register now
    # and read the finished label after the catalog lock has been released.
    self.class.current_transaction.after_commit { Nutrition::DiaryRepair.for_item(id) }
  end

  def distinct_serving_names
    names = [ serving_name, *additional_servings.pluck("name") ].map { |name| name.to_s.strip.downcase }
    errors.add(:serving_sizes, "Use a different name for each serving") unless names.uniq.size == names.size
  end

  def assign_category
    self.category ||= Items::CategoryName.for(name)
  end

  def clear_estimate
    self.nutrition_estimate = nil if slice(*LABEL_FIELDS).compact.empty?
  end

  def one_label_basis
    errors.add(:base, "Use a single nutrition label basis") if volume_label? && NUTRIENTS.any? { |key| self[key] }
  end

  def usable_photo
    errors.add(:image_url, "must be an HTTPS URL without credentials") if image_url && !Recipes::Photos.valid_url?(image_url)
  end

  def compatible_listings
    HasPackage::FIELDS.each do |field|
      next unless will_save_change_to_attribute?(field) && public_send(field)

      errors.add(field, "conflicts with a verified listing") if store_items.where.not(field => public_send(field)).exists?
    end
  end

  def valid_barcode
    errors.add(:barcode, :invalid) unless Items::Barcode.valid?(barcode)
  end
end
