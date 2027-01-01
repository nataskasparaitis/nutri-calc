# frozen_string_literal: true

# A saved label belongs either to a food or to one ingredient in a frozen batch.
class Nutrition::DiaryLabel
  attr_reader :item_id

  def self.missing(entry)
    snapshot = entry.nutrition_snapshot
    labels = if entry.item_id
      [ new(entry.item_id, snapshot, "totals", entry.millilitres.present?) ]
    else
      Array(snapshot.dig("batch", "ingredients")).map do |row|
        volume = row.key?("millilitres")
        new(row.fetch("item_id"), row, volume ? "per_100ml" : "per_100g", volume)
      end
    end
    labels.select(&:incomplete?)
  end

  def initialize(item_id, row, key, volume)
    @item_id = item_id
    @row = row
    @values = row.fetch(key)
    @volume = volume
  end

  def incomplete?
    @values.value?(nil) && !@row["estimated"] && !@row["estimate"] && !@row["volume_label"]
  end

  def fill(item)
    return 0 unless item && !item.estimated_menu? && item.volume_label? == @volume

    # A missing order weight cannot be recovered from a per-100 g panel.
    return 0 if item.restaurant? && @row["weight"].to_d != (item.portion_menu? ? 1 : 100)

    panel = (@volume ? Nutrition::Calculate.volume(item) : Nutrition::Calculate.for(source: item)).fetch(:totals)
    # A changed or unverifiable panel could belong to a different formulation.
    return 0 if @values.any? { |key, value| value && value.to_d != panel[key] }

    additions = panel.compact.select { |key, _| @values[key].nil? }
    if additions.any?
      @values.merge!(additions.transform_values(&:to_s))
      @row["recovered_nutrients"] = Array(@row["recovered_nutrients"]) | additions.keys
    end
    additions.size
  end
end
