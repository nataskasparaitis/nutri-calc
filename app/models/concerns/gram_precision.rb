# frozen_string_literal: true

module GramPrecision
  extend ActiveSupport::Concern

  included do
    validate :grams_fit_column
  end

  private

  def grams_fit_column
    # Compare before casting so values such as 0.001 cannot be stored as zero.
    unit = millilitres ? :millilitres : :grams
    amount = BigDecimal(read_attribute_before_type_cast(unit).to_s, exception: false)
    errors.add(unit, "must have at most two decimal places") if amount && amount != self[unit]
  end
end
