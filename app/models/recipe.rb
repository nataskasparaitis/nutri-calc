class Recipe < ApplicationRecord
  include HasServing

  CATEGORIES = %w[breakfast main soup salad side snack dessert baking drink sauce].freeze
  normalizes :category, with: ->(value) { value.strip.presence }
  validates :category, inclusion: { in: CATEGORIES }, allow_nil: true
  scope :in_category, ->(category) { where(category: category) if category.present? }

  def self.available_categories
    CATEGORIES & distinct.pluck(:category)
  end

  NAME_MAX_LENGTH = 191

  belongs_to :user

  has_many :recipe_items
  has_many :items, through: :recipe_items
  has_many :food_log_entries

  scope :active, -> { where(deleted_at: nil) }

  normalizes :name, with: ->(name) { Sanitize::Text.for(name) }

  scope :visible_to, ->(user) { active.where(user: user).or(published) }
  scope :published, -> { active.where(visibility: "public") }
  validates :visibility, inclusion: { in: %w[public private] }

  normalizes :image_url, with: ->(url) { url.strip.presence }
  validates :image_url, length: { maximum: 2048 }, allow_nil: true
  validate :valid_photo_url

  normalizes :description, with: ->(text) { text.strip.presence }
  validates :description, length: { maximum: 5000 }, allow_nil: true

  validates :cooked_weight_grams, numericality: { greater_than: 0, less_than_or_equal_to: 99_999.99 }, allow_nil: true

  validates :name,
    presence: true,
    length: { maximum: NAME_MAX_LENGTH },
    uniqueness: {
      scope: :user_id, conditions: -> { active }
    }

  private

  def valid_photo_url
    errors.add(:image_url, "must be an HTTPS URL without credentials") if image_url && !Recipes::Photos.valid_url?(image_url)
  end
end
