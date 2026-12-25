# frozen_string_literal: true

# Only recent, unpromoted Barbora cards with the exact SKU, name and URL
# can replace a detail request. Conditional prices always use the detail page.
class Catalog::PriceCards
  MIN_LISTINGS = 500

  def initialize(scope)
    @scope = scope
  end

  def each_page
    return unless @scope.limit(MIN_LISTINGS).count >= MIN_LISTINGS

    Catalog::BarboraPages.new.each_page do |page|
      listings = @scope.where(external_id: page.pluck(:external_id)).index_by(&:external_id)
      yield page.filter_map { |row| verified(row, listings[row[:external_id]]) }
    end
  end

  private

  def verified(row, listing)
    return unless listing && listing.source_url == row[:url] && listing.original_name == row[:name]
    return unless row[:regular].is_a?(Numeric) && row[:regular].positive? && row[:regular].to_s.match?(/\A\d{1,6}(?:\.\d{1,2})?\z/)

    row.merge(listing_id: listing.id, item_id: listing.item_id, price_cents: (row[:regular].to_d * 100).to_i,
      checked_at: Time.current.iso8601(6))
  end
end
