# frozen_string_literal: true

class CatalogJob < ApplicationJob
  def perform(id)
    Catalog::Launch.perform(id)
  end
end
