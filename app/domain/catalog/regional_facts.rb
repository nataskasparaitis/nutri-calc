# frozen_string_literal: true

require "tempfile"
require "zlib"

# Build a compact input for FactsLabel without retaining the global export in memory.
class Catalog::RegionalFacts
  def initialize(markets: "en:lithuania")
    @tags = markets.split(",").map(&:strip).uniq
    raise ArgumentError, "Use country tags such as en:lithuania" if @tags.empty? || @tags.any? { |t| !t.match?(/\Aen:[a-z-]+\z/) }

    @prefilter = Regexp.union(@tags)
  end

  def extract(source, output)
    raise ArgumentError, "Choose a separate output path" if File.expand_path(source) == File.expand_path(output)

    total = kept = 0
    Tempfile.create("facts", File.dirname(output)) do |file|
      file.binmode
      each_line(source) do |line|
        total += 1
        next unless @prefilter.match?(line)

        product = regional_product(line)
        next unless product

        file.puts(JSON.generate(product))
        kept += 1
      end
      raise ArgumentError, "No usable regional labels found" if kept.zero?

      file.close
      File.rename(file.path, output)
    end
    { rows: total, labels: kept, markets: @tags }
  end

  private

  def each_line(path, &block)
    if path.end_with?(".gz")
      Zlib::GzipReader.open(path) { |io| io.each_line(&block) }
    else
      File.foreach(path, &block)
    end
  end

  def regional_product(line)
    row = JSON.parse(line)
    return unless row.is_a?(Hash) && Array(row["countries_tags"]).intersect?(@tags)
    return unless Items::Barcode.valid?(row["code"]) && row["quantity"].is_a?(String)

    details = Items::OpenFoodFacts.suggestion(row, row["code"])
    return if details[:nutriments].empty? || details[:name].blank?
    return unless Catalog::FactsLabel.new(details).evidence(Item.new(Retail::Quantity.parse(details[:quantity])), independent: true)

    row.slice("code", "brands", "product_name_lt", "product_name")
      .merge(details.slice(:quantity, :nutrition_data_per, :nutriments).stringify_keys)
  rescue JSON::ParserError
    nil
  end
end
