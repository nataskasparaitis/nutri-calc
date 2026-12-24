# frozen_string_literal: true

class RetailImport < ApplicationRecord
  belongs_to :user
  belongs_to :store
  has_many :import_rows

  validates :max_products, numericality: { only_integer: true, in: 1..500 }
  validate :supported_url

  # Category discovery can make 20 bounded requests before its first heartbeat.
  def retryable?
    %w[ready failed].include?(state) || (%w[queued running].include?(state) && updated_at < 30.minutes.ago)
  end

  def provider
    Retail::Sources.for(store)
  end

  def status
    attributes.slice("id", "state", "complete", "store_id", "url").merge("retryable" => retryable?, "counts" => import_rows.group(:state).count)
  end

  private

  def supported_url
    errors.add(:url, :invalid) unless provider && provider.allowed?(url)
  end
end
