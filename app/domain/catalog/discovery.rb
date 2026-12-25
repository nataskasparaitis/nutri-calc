# frozen_string_literal: true

class Catalog::Discovery
  def initialize(store)
    @store = store
  end

  def discover
    pages.each_page do |rows|
      fresh = rows.uniq { |row| row[:external_id] }
      known = StoreItem.where(store: @store).where(external_id: fresh.pluck(:external_id)).pluck(:external_id).to_set
      fresh.reject! { |row| known.include?(row[:external_id]) }
      yield fresh
    end
  end

  private

  def pages
    case @store.source
    when "rimi", "lastmile" then Catalog::Sitemaps.new(@store.source)
    when "barbora" then Catalog::BarboraPages.new
    else Catalog::Leaflets.new(@store.source)
    end
  end
end
