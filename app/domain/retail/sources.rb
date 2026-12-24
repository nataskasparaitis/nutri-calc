# frozen_string_literal: true

module Retail::Sources
  PROVIDERS = { "rimi" => Retail::Rimi, "iki" => Retail::Iki, "maxima" => Retail::Maxima, "lidl" => Retail::Lidl, "barbora" => Retail::Barbora }.freeze

  def self.for(store)
    PROVIDERS[store.source] if store.enabled?
  end
end
