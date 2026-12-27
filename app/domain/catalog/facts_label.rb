# frozen_string_literal: true

class Catalog::FactsLabel
  FIELDS = Items::OpenFoodFacts::NUTRIENTS.zip(Item::NUTRIENTS).to_h.freeze
  LOCK = Mutex.new
  # Allow up to 12 catalog lookups per minute across this process's workers.
  LOOKUP_INTERVAL = 5.seconds

  # Use a single request lane for background work, including multi-store runs.
  def self.lookup(barcode)
    result = LOCK.synchronize do
      sleep(LOOKUP_INTERVAL)
      Items::OpenFoodFacts.for(barcode: barcode)
    end
    raise Retail::Client::Blocked if result[:blocked]
    raise Retail::Client::Failure if result[:status] == "unavailable"
    return unless result[:status] == "suggestion"

    new(result.fetch(:suggestion))
  end

  # Optional regional JSONL extract. Never submit the entire catalog as search queries.
  def self.each_local(path)
    File.foreach(path) do |line|
      product = JSON.parse(line)
      next unless product.is_a?(Hash) && Items::Barcode.valid?(product["code"])

      yield new(Items::OpenFoodFacts.suggestion(product, product["code"]))
    rescue JSON::ParserError
      next
    end
  end

  attr_reader :barcode, :pack, :name

  def initialize(details)
    @barcode = details.fetch(:barcode)
    @name = [ details[:brands], details[:name], details[:quantity] ].compact.join(" ").squish
    @pack = Retail::Quantity.parse(details[:quantity])
    @basis = details[:nutrition_data_per].to_s.downcase.delete(" ")
    @nutrients = details.fetch(:nutriments).slice(*FIELDS.keys).transform_keys(FIELDS)
  end

  def evidence(item, independent: false)
    return if item.gtin && item.gtin != barcode.rjust(14, "0")
    return if pack.empty? || pack.any? { |key, amount| item[key] != amount.to_d }
    return if item.package_count.to_i > 1 && !pack[:package_count]

    # The legacy OFF _100g keys are also used for millilitres. Require
    # a matching dimension for legacy fills. An audit can compare either basis.
    panel = if @basis == "100g" && (pack[:package_weight_grams] || independent)
      @nutrients
    elsif @basis == "100ml" && (pack[:package_volume_ml] || independent)
      Retail::Label.by_volume(@nutrients)
    end
    return if panel.blank?

    { source: "Open Food Facts (ODbL)", url: "https://world.openfoodfacts.org/product/#{barcode}",
      name: name, nutrients: panel }
  end
end
