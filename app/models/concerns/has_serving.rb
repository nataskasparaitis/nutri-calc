# frozen_string_literal: true

module HasServing
  extend ActiveSupport::Concern

  included do
    validates :serving_name, presence: true, length: { maximum: 60 }, if: -> { self[serving_key] }
    validates :serving_grams, numericality: { greater_than: 0, less_than_or_equal_to: 99_999.99 },
      if: -> { serving_name? && serving_key == :serving_grams }
  end

  def serving_key
    :serving_grams
  end

  def serving_attributes
    return {} unless self[serving_key]

    { serving_name: serving_name, serving_key => self[serving_key].to_f }
  end
end
