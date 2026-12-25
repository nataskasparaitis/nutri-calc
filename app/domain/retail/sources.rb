# frozen_string_literal: true

module Retail::Sources
  PROVIDERS = {
    "rimi" => Retail::Rimi,
    "barbora" => Retail::Barbora,
    "iki" => Retail::Iki,
    "lastmile" => Retail::Lastmile,
    "maxima" => Retail::Maxima,
    "lidl" => Retail::Lidl
  }.freeze

  def self.for(store)
    return if store.source == "lastmile" && store.area.present?

    PROVIDERS[store.source] if store.enabled?
  end
end
