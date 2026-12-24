# frozen_string_literal: true

class SchedulePricesJob < ApplicationJob
  def perform
    Store.where(enabled: true, source: Retail::Sources::PROVIDERS.keys).find_each do |store|
      RefreshPricesJob.perform_later(store.id)
    end
  end
end
