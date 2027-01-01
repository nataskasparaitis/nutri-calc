# frozen_string_literal: true

# Reviewed Lithuanian retail labels. Do not match fountain drinks, infusions
# or an unspecified flavour by brand alone.
class Menus::PackagedDrink
  COKE = "https://www.coca-cola.com/lt/lt/brands"
  LABELS = {
    # Menu name and ml => source, kcal, protein, carbs, fat and salt per 100 ml
    [ "Coca-Cola PET", 500 ] => [ "#{COKE}/coca-cola", 42, 0, 10.6, 0, 0 ],
    [ "Coca-Cola Zero PET", 500 ] => [ "#{COKE}/coca-cola-zero", 0.2, 0, 0, 0, 0.02 ],
    [ "Sprite PET", 500 ] => [ "#{COKE}/sprite", 37, 0, 9, 0, 0.03 ],
    [ "Red Bull Coconut Berry", 250 ] => [
      "https://www.rimi.lt/e-parduotuve/en/products/drinks/energy-drinks/energinis-ger-red-bull-white-edition-0-25l-sk/p/1365519",
      45, 0, 11, 0, 0.1
    ]
  }.freeze

  def self.match(name, size)
    ml = Retail::Quantity.parse(size)[:package_volume_ml]
    label = LABELS[[ name, ml.to_i ]]
    return unless label && ml == ml.to_i

    url, *values = label
    totals = values.map { |value| (value.to_d * ml.to_d / 100).round(2) }
    [ Item::PORTION_NUTRIENTS.zip(totals).to_h, ml, url ]
  end
end
