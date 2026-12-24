# frozen_string_literal: true

class WatchState < ApplicationRecord
  belongs_to :price_watch
  belongs_to :store_item
end
