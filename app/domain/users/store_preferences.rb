# frozen_string_literal: true

class Users::StorePreferences
  CARDS = %w[aciu iki lidl_plus rimi].freeze

  def self.valid?(choices)
    area, channel, cards, stores = choices.values_at("area", "channel", "cards", "stores")
    return false unless area.is_a?(String) && area.length <= 100 && [ "", "online", "in_store" ].include?(channel)
    return false unless cards.is_a?(Array) && cards == cards.uniq && (cards - CARDS).empty?
    return false unless stores.is_a?(Array) && stores.all? { |id| id.is_a?(Integer) && id.between?(1, 2**53 - 1) }

    matches = Store.all
    matches = matches.where(area: area) unless area.empty?
    unless channel.empty?
      sources = Store::SOURCES.select { |_key, details| details.second == channel }
      matches = matches.where(source: sources.keys)
    end
    return matches.exists? if stores.empty? && (area.present? || channel.present?)

    matches.where(id: stores).count == stores.length
  end
end
