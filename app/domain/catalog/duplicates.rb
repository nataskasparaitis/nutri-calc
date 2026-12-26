# frozen_string_literal: true

# Keep one incremental index per import. Re-read candidates before trusting them
# because a moderator may edit or retire foods while a run is in progress.
class Catalog::Duplicates
  CORE = %i[calories_per_100g protein_per_100g fat_per_100g carbohydrate_per_100g].freeze

  def initialize
    @keys = Hash.new { |hash, key| hash[key] = [] }
    @cursor = 0
  end

  def report
    load_new
    groups = @keys.values.select { |ids| ids.size > 1 }
    items = Item.active.where(id: groups.flatten).index_by(&:id)
    groups.filter_map do |ids|
      matches = items.values_at(*ids).compact
      next unless matches.size > 1

      fields = Item::NUTRIENTS.select { |field| matches.map(&field).compact.uniq.size > 1 }
      { items: matches.map { |i| { id: i.id, name: i.name } }, differences: fields }
    end
  end

  # A nonempty, uncertain match must be held instead of creating another item.
  def candidates(data)
    load_new
    key = Retail::ProductKey.for(data.fetch(:name), data)
    Item.where(id: @keys.fetch(key, [])).select do |item|
      Retail::ProductKey.for(item.name, item.package_attributes) == key
    end
  end

  def self.compatible?(item, data)
    return false if item.deleted_at || item.nutrition_estimate || item.package_attributes.empty?
    return false unless Retail::ProductKey.for(item.name, item.package_attributes) == Retail::ProductKey.for(data.fetch(:name), data)
    return false if data[:barcode] && data[:barcode].rjust(14, "0") != item.gtin

    shared = Item::NUTRIENTS.select { |field| data[field] && item[field] }
    (shared & CORE).size >= 3 && shared.all? { |field| data[field].to_d == item[field] }
  end

  private

  def load_new
    Item.where("id > ?", @cursor).order(:id).pluck(:id, :name, *HasPackage::FIELDS).each do |id, name, *sizes|
      @keys[Retail::ProductKey.for(name, HasPackage::FIELDS.zip(sizes).to_h)] << id
      @cursor = id
    end
  end
end
