# frozen_string_literal: true

class Store < ApplicationRecord
  SOURCES = {
    "rimi" => %w[Rimi online catalog],
    "barbora" => %w[Barbora online catalog],
    "maxima" => %w[Maxima in_store promotions],
    "lastmile" => %w[IKI online catalog],
    "iki" => %w[IKI in_store promotions],
    "lidl" => %w[Lidl in_store promotions]
  }.freeze

  validates :source, inclusion: { in: SOURCES.keys }
  validates :area, length: { maximum: 100 }, uniqueness: { scope: :source }
  normalizes :area, with: ->(area) { area.strip }

  def details
    retailer, channel, coverage = SOURCES.fetch(source)
    { imports_available: Retail::Sources.for(self).present?, id: id, retailer: retailer, channel: channel, coverage: coverage, area: area, source: source }
  end
end
