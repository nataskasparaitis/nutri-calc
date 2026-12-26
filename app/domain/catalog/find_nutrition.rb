# frozen_string_literal: true

class Catalog::FindNutrition
  def initialize(run)
    @store = run.store
    @dry_run = run.dry_run
  end

  def discover(&block)
    scope = Catalog::RecoverNutrition.scope(StoreItem.confirmed.where(store: @store))
    scope.find_in_batches(batch_size: 250) do |batch|
      block.call(batch.map do |listing|
        { listing_id: listing.id, item_id: listing.item_id, external_id: listing.external_id,
          name: listing.original_name, url: listing.source_url }
      end)
    end
  end

  def prepare(input)
    listing = StoreItem.confirmed.find_by(id: input[:listing_id], item_id: input[:item_id], store: @store)
    return -> { "review" } unless listing

    item = listing.item
    original = NutritionMatch.baseline_for(item)
    facts = Catalog::FactsLabel.lookup(item.barcode) if Items::Barcode.valid?(item.barcode)
    exact = facts&.evidence(item)
    candidates = suggestions(item) unless exact
    lambda do
      listing.lock!
      item.lock!
      next "review" if listing.item_id != item.id || item.deleted_at || original != NutritionMatch.baseline_for(item)

      if exact
        Catalog::NutritionFill.new(item, **exact).call(dry_run: @dry_run, origin: "barcode")
      else
        outcomes = candidates.map do |candidate|
          Catalog::NutritionFill.new(item, **candidate).call(dry_run: @dry_run, reason: "similar_product")
        end
        outcomes.include?("review") ? "review" : "unchanged"
      end
    end
  end

  private

  def index
    @index ||= begin
      search = Catalog::LabelIndex.new
      others = Item.active.joins(:store_items).where.not(store_items: { store_id: @store.id }).distinct
      others.pluck(:id, :name, *HasPackage::FIELDS).each do |id, name, *sizes|
        search.add(name, HasPackage::FIELDS.zip(sizes).to_h, id)
      end
      dataset = ENV["OFF_PRODUCTS_JSONL"]
      if dataset.present?
        Catalog::FactsLabel.each_local(dataset) do |label|
          search.add(label.name, label.pack, label)
        end
      end
      search
    end
  end

  def suggestions(item)
    index.find(item).without(item.id).lazy.filter_map do |result|
      if result.is_a?(Catalog::FactsLabel)
        result.evidence(item)
      else
        shop_candidate(item, result)
      end
    end.select { |match| match[:nutrients].keys.any? { |key| item[key].nil? } }.first(3)
  end

  def shop_candidate(item, id)
    other = Item.active.find_by(id: id, nutrition_estimate: nil)
    return unless other
    return if item.gtin && other.gtin && item.gtin != other.gtin
    return if HasPackage::FIELDS.any? { |field| item[field] && other[field] && item[field] != other[field] }

    { source: "catalog", name: other.name, url: "/foods/#{other.id}",
      nutrients: Item::LABEL_FIELDS.index_with { |key| other[key] }.compact }
  end
end
