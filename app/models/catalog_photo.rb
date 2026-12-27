# frozen_string_literal: true

class CatalogPhoto < ApplicationRecord
  # Changing the algorithm gives new photos their own cache namespace.
  def self.key(url)
    Digest::SHA256.hexdigest("crop-v1:#{url}")
  end
end
