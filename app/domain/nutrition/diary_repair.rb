# frozen_string_literal: true

class Nutrition::DiaryRepair
  def self.for_item(item_id)
    run(DiaryNutritionGap.entries_for(item_id), apply: true)
  end

  def self.run(scope = FoodLogEntry.all, apply: false)
    result = { entries: 0, nutrients: 0, pending_labels: 0 }
    scope.in_batches(of: 200) do |batch|
      FoodLogEntry.transaction do
        entries = batch.order(:id).lock(apply).to_a
        new(entries, apply: apply).call.each { |key, n| result[key] += n }
      end
    end
    result
  end

  # Also used inside the transaction that creates, copies or edits entries.
  def initialize(entries, apply: true)
    @entries = entries
    @apply = apply
    @pending = []
    @result = { entries: 0, nutrients: 0 }
  end

  def call
    labels = @entries.map { |entry| [ entry, Nutrition::DiaryLabel.missing(entry) ] }
    ids = labels.flat_map { |_, rows| rows.map(&:item_id) }.uniq
    # A concurrent label edit must either be visible here or see the committed gaps.
    foods = Item.active.where(id: ids, nutrition_estimate: nil).order(:id)
    foods = foods.lock("FOR SHARE") if @apply
    items = foods.index_by(&:id)
    labels.each { |entry, rows| repair(entry, rows, items) }
    if @apply
      existing = @entries.reject(&:previously_new_record?).map(&:id)
      DiaryNutritionGap.sync(existing, @pending)
    end
    @result.merge(pending_labels: @pending.size)
  end

  private

  def repair(entry, rows, items)
    count = rows.sum do |row|
      filled = row.fill(items[row.item_id])
      @pending << [ row.item_id, entry.id ] if row.incomplete?
      filled
    end
    return if count.zero?

    @result[:entries] += 1
    @result[:nutrients] += count
    return unless @apply

    snapshot = entry.nutrition_snapshot
    if snapshot["batch"]
      totals = Nutrition::RecipeBatch.new(snapshot.fetch("batch")).basis.fetch(:totals)
      totals.each { |key, value| snapshot["totals"][key] ||= value.to_s if value }
    end
    # These rows are locked. Write only the label, without triggering portion
    # callbacks or re-validating retired foods and recipes.
    entry.update_columns(nutrition_snapshot: snapshot)
  end
end
