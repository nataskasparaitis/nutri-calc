# frozen_string_literal: true

class Retail::Match
  def initialize(store, data)
    @store = store
    @data = data.symbolize_keys
  end

  def call
    listing = StoreItem.find_by(store: @store, external_id: @data.fetch(:external_id))
    known = listing&.item
    barcode = @data[:barcode]
    exact = Item.active.find_by(gtin: barcode.rjust(14, "0")) if Items::Barcode.valid?(barcode)
    item = known || exact
    rejected = ListingReview.rejected(@store, @data[:external_id])
    conflicts = []
    conflicts << :rejected if [ item, exact ].compact.any? { |candidate| rejected.include?(candidate.id) }
    conflicts << :identity if known && listing.original_name != @data[:name]
    conflicts << :barcode if barcode && (!exact || exact != item) && item
    conflicts << :deleted if item&.deleted_at
    if item
      HasPackage::FIELDS.each do |field|
        recorded = [ item, listing ].compact.filter_map { |record| record.public_send(field) }
        conflicts << field if @data[field] && recorded.any? { |size| size != @data[field].to_d }
      end
    end

    {
      matched_id: (item.id if item && conflicts.empty?),
      conflicts: conflicts,
      candidates: ([ item, exact ].compact + suggestions).uniq.reject { |candidate| rejected.include?(candidate.id) }.first(5).map { |candidate| evidence(candidate) }
    }
  end

  private

  def suggestions
    tokens = [ @data[:brand], @data[:variant], @data[:name] ].join(" ").downcase.scan(/\p{L}{4,}/).uniq.first(6)
    return [] if tokens.empty?

    conditions = tokens.map { |token| Item.active.where("name LIKE ?", "%#{token}%") }
    conditions.reduce(:or).order(:id).limit(30).sort_by { |item| -score(item, tokens) }
  end

  def score(item, tokens)
    tokens.count { |word| item.name.downcase.include?(word) } * 5 + evidence(item)[:agree].size
  end

  def evidence(item)
    keys = (HasPackage::FIELDS + Item::NUTRIENTS).select { |key| @data[key] && item.public_send(key) }
    agree, differ = keys.partition { |key| @data[key].to_d == item.public_send(key) }
    { id: item.id, name: item.name, agree: agree, differ: differ }
  end
end
