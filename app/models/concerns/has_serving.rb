# frozen_string_literal: true

module HasServing
  extend ActiveSupport::Concern

  included do
    validates :serving_name, presence: true, length: { maximum: 60 }, if: :serving_grams?
    validates :serving_grams, numericality: { greater_than: 0, less_than_or_equal_to: 99_999.99 }, if: :serving_name?
  end

  def serving_attributes
    return {} unless serving_grams

    { serving_name: serving_name, serving_grams: serving_grams.to_f }
  end
end
