# frozen_string_literal: true

class Catalog::LabelSources
  def initialize(manufacturers: nil, facts: nil, shops: false, photos: nil)
    @photos = Hash.new { |hash, key| hash[key] = [] }
    load_photos(photos) if photos
    @manufacturers = Hash.new { |hash, key| hash[key] = [] }
    @facts = Hash.new { |hash, key| hash[key] = [] }
    @shops = shops
    load_manufacturers(manufacturers) if manufacturers
    Catalog::FactsLabel.each_local(facts) { |row| @facts[row.barcode.rjust(14, "0")] << row } if facts
  end

  def for(item)
    rows = @manufacturers.fetch(item.id, []).filter_map do |row|
      result = Catalog::ManufacturerLabel.read(item, row)
      result.merge(barcode: Retail::ProductBarcode.read(row)) if result
    end
    @facts.fetch(item.gtin, []).each do |fact|
      result = fact.evidence(item, independent: true)
      rows << result.merge(barcode: fact.barcode) if result
    end
    @photos.fetch(item.id, []).each do |row|
      next unless row["name"] == item.name && row["pack"] == item.package_attributes.stringify_keys
      next if row["image_url"] && row["image_url"] != item.image_url
      next if row["barcode"] && item.gtin && row["barcode"].rjust(14, "0") != item.gtin

      rows << { source: "photo", url: row["image_url"] || "/foods/#{item.id}", name: item.name,
        nutrients: row["nutrients"].symbolize_keys, barcode: row["barcode"] }
    end
    rows.concat(item.store_items.filter_map { |listing| shop(listing) }) if @shops
    rows
  end

  private

  def load_photos(path)
    File.foreach(path) do |line|
      row = JSON.parse(line)
      next unless row.is_a?(Hash) && row["status"] == "unverified" && row["nutrients"].is_a?(Hash)
      next if row["barcode"] && !Items::Barcode.valid?(row["barcode"])
      next if row["image_url"] && !Recipes::Photos.valid_url?(row["image_url"])
      next unless row["nutrients"].all? { |key, n| Item::LABEL_FIELDS.include?(key.to_sym) && n.is_a?(Numeric) }

      @photos[row["item_id"]] << row
    rescue JSON::ParserError
      next
    end
  end

  def load_manufacturers(path)
    File.foreach(path) do |line|
      row = JSON.parse(line)
      next unless row.is_a?(Hash) && Recipes::Photos.valid_url?(row["url"])

      @manufacturers[row["item_id"]] << row
    rescue JSON::ParserError
      next
    end
  end

  def shop(listing)
    return unless %w[rimi barbora lastmile].include?(listing.store.source)

    data = Catalog::Reader.new(listing.store).read(url: listing.source_url, external_id: listing.external_id)
    return unless data && Retail::Refresh.new(listing).compatible?(data)

    panel = data.slice(*Item::LABEL_FIELDS).compact
    return if panel.empty? && !data[:unverified_label]

    { source: listing.store.source, url: listing.source_url, name: data[:name], nutrients: panel,
      unverified_label: data[:unverified_label] }.compact
  rescue Retail::Client::Blocked
    raise
  rescue Retail::Client::Failure
    nil
  end
end
