# frozen_string_literal: true

class Retail::Quantity
  UNITS = {
    "kg" => [ :package_weight_grams, 1000 ], "g" => [ :package_weight_grams, 1 ],
    "l" => [ :package_volume_ml, 1000 ], "ml" => [ :package_volume_ml, 1 ],
    "vnt" => [ :package_count, 1 ]
  }.freeze

  def self.parse(label)
    match = label.to_s.downcase.tr(",", ".").match(/\A(?:(\d+)\s*[x×]\s*)?(\d+(?:\.\d+)?)\s*(kg|g|l|ml|vnt)\.?\z/)
    return {} unless match

    field, factor = UNITS.fetch(match[3])
    count = match[1]
    total = match[2].to_d * factor * (count || 1).to_i
    result = { field => total.to_f }
    result[:package_count] = count.to_i if count && field != :package_count
    result
  end
end
