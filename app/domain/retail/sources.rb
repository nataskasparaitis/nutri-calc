# frozen_string_literal: true

module Retail::Sources
  PROVIDERS = { "rimi" => Retail::Rimi, "barbora" => Retail::Barbora }.freeze

  def self.for(store)
    PROVIDERS[store.source] if store.enabled?
  end
end
