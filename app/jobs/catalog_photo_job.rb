# frozen_string_literal: true

# Bulk imports already fetch the image for matching. Individual edits and
# approved previews only need to index the final, committed URL.
class CatalogPhotoJob < ApplicationJob
  self.enqueue_after_transaction_commit = true

  def self.schedule(item)
    perform_later(item.id) if item.saved_change_to_image_url? && Catalog::Photos.allowed?(item.image_url)
  end

  def perform(id)
    url = Item.active.where(id: id).pick(:image_url)
    Catalog::Photos.new(write: true).fetch(url)
  end
end
