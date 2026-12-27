# frozen_string_literal: true

class Retail::Match
  def initialize(store, data)
    @store = store
    @data = data.symbolize_keys
  end

  def call(include_suggestions: true, duplicates: nil)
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

    result = { matched_id: (item.id if item && conflicts.empty?), conflicts: conflicts }
    return result unless include_suggestions

    # Show the same candidates that can hold a bulk import. Only a reviewed
    # listing or a verified barcode can preselect a match in a manual preview.
    preferred = duplicates ? duplicates.candidates(@data, store_id: @store.id).reject(&:deleted_at) : []
    candidates = ([ item, exact ].compact + preferred + suggestions).uniq
    candidates.reject! { |candidate| rejected.include?(candidate.id) }
    result.merge(candidates: candidates.first(5).map { |candidate| evidence(candidate) })
  end

  private

  def suggestions
    tokens = [ @data[:brand], @data[:variant], @data[:name] ].join(" ").downcase.scan(/\p{L}{4,}/).uniq.first(6)
    return [] if tokens.empty?

    # Common terms such as "duona" can fill the whole shortlist. Prioritize
    # matching words and pack sizes before limiting the candidates we load.
    fields = Item.arel_table
    words = tokens.map { |token| fields[:name].matches("%#{token}%") }
    size = @data.slice(*HasPackage::FIELDS).compact.map { |key, value| fields[key].eq(value) }
    priority = Arel::Nodes::Case.new.when((words + size).reduce(:and)).then(0).else(1)
    Item.active.where(words.reduce(:or)).order(priority, :id).limit(30).sort_by { |item| -score(item, tokens) }
  end

  def score(item, tokens)
    @key ||= Retail::ProductKey.for(@data[:name].to_s, @data)
    exact_pack = @key == Retail::ProductKey.for(item.name, item.package_attributes)
    (exact_pack ? 100 : 0) + tokens.count { |word| item.name.downcase.include?(word) } * 5 + evidence(item)[:agree].size
  end

  def evidence(item)
    keys = (HasPackage::FIELDS + Item::LABEL_FIELDS).select { |key| @data[key] && item.public_send(key) }
    agree, differ = keys.partition { |key| @data[key].to_d == item.public_send(key) }
    { id: item.id, name: item.name, agree: agree, differ: differ }
  end
end
