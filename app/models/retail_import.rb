# frozen_string_literal: true

class RetailImport < ApplicationRecord
  belongs_to :user
  belongs_to :store
  has_many :import_rows

  validates :max_products, numericality: { only_integer: true, in: 1..500 }
  validate :supported_url

  def provider
    Retail::Sources.for(store)
  end

  def status
    attributes.slice("id", "state", "complete", "store_id", "url").merge("counts" => import_rows.group(:state).count)
  end

  private

  def supported_url
    errors.add(:url, :invalid) unless provider && provider.allowed?(url)
  end
end
