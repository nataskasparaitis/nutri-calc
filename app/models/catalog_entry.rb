# frozen_string_literal: true

class CatalogEntry < ApplicationRecord
  belongs_to :catalog_run
end
