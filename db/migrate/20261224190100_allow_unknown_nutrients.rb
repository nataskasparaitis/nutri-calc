# frozen_string_literal: true

class AllowUnknownNutrients < ActiveRecord::Migration[8.1]
  FIELDS = %i[calories fat carbohydrate fiber protein salt].freeze

  def change
    FIELDS.each { |field| change_column_null :items, "#{field}_per_100g", true }
  end
end
