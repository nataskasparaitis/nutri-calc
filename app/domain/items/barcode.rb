# frozen_string_literal: true

class Items::Barcode
  def self.valid?(value)
    return false unless value.is_a?(String) && value.match?(/\A(?:\d{8}|\d{12,14})\z/)

    # Count from the check digit so the same weights work for every GTIN length.
    sum = value.reverse.each_char.with_index.sum { |digit, index| digit.to_i * (index.even? ? 1 : 3) }
    sum.positive? && (sum % 10).zero?
  end
end
