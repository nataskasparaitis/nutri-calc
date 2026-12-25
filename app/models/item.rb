class Item < ApplicationRecord
  include HasServing
  include HasPackage

  NAME_MAX_LENGTH = 191
  IMAGE_URL_MAX_LENGTH = 2048
  MAX_CALORIES_PER_100G = 999.99
  GRAMS_PER_100G = %i[fat_per_100g carbohydrate_per_100g fiber_per_100g protein_per_100g salt_per_100g].freeze

  NUTRIENTS = [ :calories_per_100g, *GRAMS_PER_100G ].freeze

  belongs_to :creator, class_name: "User", optional: true, inverse_of: :created_items

  has_many :store_items
  has_many :recipe_items
  has_many :favorite_items
  has_many :food_log_entries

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

  validates :calories_per_100g, allow_nil: true, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_CALORIES_PER_100G }
  validates(*GRAMS_PER_100G, allow_nil: true, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 })

  private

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
