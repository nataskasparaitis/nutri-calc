# frozen_string_literal: true

# Each worker keeps an incremental shortlist. Always check the current food and
# its confirmed shop names again before trusting an index hit.
class Catalog::Duplicates
  def initialize
    @index = Hash.new { |hash, key| hash[key] = [] }
    @item_cursor = @listing_cursor = 0
  end

  def report
    groups = Hash.new { |hash, key| hash[key] = [] }
    Item.order(:id).pluck(:id, :name, *HasPackage::FIELDS).each do |id, name, *sizes|
      key = Catalog::ProductName.new(name, HasPackage::FIELDS.zip(sizes).to_h)
      groups[[ key.words, key.pack ]] << id
    end
    duplicates = groups.values.select { |ids| ids.size > 1 }
    items = Item.active.where(id: duplicates.flatten).index_by(&:id)
    duplicates.filter_map do |ids|
      matches = items.values_at(*ids).compact
      next unless matches.size > 1

      fields = Item::LABEL_FIELDS.select { |field| matches.map(&field).compact.uniq.size > 1 }
      { items: matches.map { |i| { id: i.id, name: i.name } }, differences: fields }
    end
  end

  def candidates(data, store_id: nil)
    load_new
    key = Catalog::ProductName.new(data.fetch(:name), data)
    hits = keys(key).flat_map { |token| @index.fetch(token, []) }.uniq
    ids = hits.filter_map do |id, name|
      id if key.similarity(name) || (data[:fingerprint] && Catalog::VisualMatch.possible?(key, name))
    end
    items = Item.where(id: ids.uniq).preload(:store_items).to_a
    scores = Catalog::VisualMatch.distances(data[:fingerprint], items)
    matches = items.select do |item|
      close = scores.fetch(item.id, Float::INFINITY) <= Catalog::VisualMatch::REVIEW
      self.class.names(item).any? do |name|
        candidate?(key.similarity(name), item, data, store_id) || (close && Catalog::VisualMatch.possible?(key, name))
      end
    end
    matches.sort_by! { |item| scores.fetch(item.id, Float::INFINITY) }
    # A merged food can have both a retired row and a live shop alias.
    # Retired rows alone still hold the import to avoid recreating them.
    matches.reject(&:deleted_at).presence || matches
  end

  def self.names(item)
    [ item.name, *item.store_items.map(&:original_name) ].uniq.map do |name|
      Catalog::ProductName.new(name, item.package_attributes)
    end
  end

  def self.compatible?(item, data)
    return false if item.deleted_at || item.nutrition_estimate
    return false unless item.package_weight_grams || item.package_volume_ml
    return false if data[:barcode] && data[:barcode].rjust(14, "0") != item.gtin

    key = Catalog::ProductName.new(data.fetch(:name), data)
    return false unless key.specific?

    labels = names(item)
    return false unless key.variants == labels.first.variants
    distance = Catalog::VisualMatch.distances(data[:fingerprint], [ item ])[item.id]
    return false if distance && distance > Catalog::VisualMatch::CONFLICT
    return false unless labels.any? { |name| key.equivalent?(name) || Catalog::VisualMatch.supports?(key, name, distance) }

    Catalog::DuplicateLabel.new(item, data).agree?
  end

  private

  def candidate?(similarity, item, data, store_id)
    return false unless similarity
    return true if %i[exact close].include?(similarity)
    return false if item.store_items.any? { |listing| listing.store_id == store_id }

    similarity == :extended || corroborated?(item, data)
  end

  def corroborated?(item, data)
    (data[:image_url].present? && data[:image_url] == item.image_url) || Catalog::DuplicateLabel.new(item, data).close?
  end

  def keys(name)
    tokens = name.terms.presence || name.words
    keys = tokens.map { |word| [ name.pack, word ] }
    keys << name.printed if name.printed
    keys
  end

  def add(id, name, sizes)
    key = Catalog::ProductName.new(name, HasPackage::FIELDS.zip(sizes).to_h)
    entry = [ id, key ]
    keys(key).each { |token| @index[token] << entry }
  end

  def load_new
    Item.where("id > ?", @item_cursor).order(:id).pluck(:id, :name, *HasPackage::FIELDS).each do |id, name, *sizes|
      add(id, name, sizes)
      @item_cursor = id
    end

    fields = HasPackage::FIELDS.map { |field| Item.arel_table[field] }
    StoreItem.joins(:item).where("store_items.id > ?", @listing_cursor).order(:id)
      .pluck(:id, :item_id, :original_name, "items.name", *fields).each do |id, item_id, name, title, *sizes|
        add(item_id, name, sizes) unless name == title
        @listing_cursor = id
      end
  end
end
