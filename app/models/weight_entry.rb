# frozen_string_literal: true

class WeightEntry < ApplicationRecord
  belongs_to :user

  validates :measured_on, presence: true, uniqueness: { scope: :user_id }
  validates :kilograms, numericality: { greater_than: 0, less_than_or_equal_to: 99_999.99 }
end
