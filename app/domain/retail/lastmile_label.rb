# frozen_string_literal: true

class Retail::LastmileLabel
  NUTRIENTS = {
    "fat" => :fat_per_100g, "protein" => :protein_per_100g, "carbs" => :carbohydrate_per_100g,
    "salt" => :salt_per_100g
  }.freeze

  # Some produce, tea, spices and water have no nutrition panel. Never infer
  # edibility from the seller alone, as its catalogue includes household goods.
  GROCERIES = %w[
    bananai obuoliai kriaušės slyvos abrikosai persikai nektarinai avokadai mangai
    apelsinai mandarinai citrinos greipfrutai kiviai braškės šilauogės avietės
    vynuogės granatai vyšnios ananasai arbūzai melionai datulės
    morkos bulvės kopūstai brokoliai agurkai pomidorai paprikos svogūnai
    česnakai cukinijos baklažanai burokėliai moliūgai ridikėliai salotos špinatai
    pievagrybiai krapai petražolės kalendros čiobreliai bazilikai raudonėliai
    pipirai prieskoniai cinamonas druska kiaušiniai duona ryžiai sviestas varškė
    kava arbata
  ].freeze
  FRESH = (GROCERIES + %w[
    avokadas ananasas mangas agurkas salierai salieras porai česnakas kopūstas
    imbieras cukinija baklažanas salota grybai
    lašiša lašišos upėtakis upėtakio karpis silkė skumbrė menkės krevetės
    kiaulienos jautienos veršienos kalakutienos vištienos viščiukų viščiukas
    ledai koldūnai pica
  ]).to_set.freeze
  EXCLUDED = /pašar|šunims|katėms|gyvūnams|kraikas|paukščiams|skanėstai šun|maisto papild|sėklos sėjai|trąšos/i

  def initialize(product)
    @data = product
    @nutrition = product["nutrition"].is_a?(Hash) ? product["nutrition"] : {}
  end

  def food?(name)
    return false if EXCLUDED.match?(name) || Items::CategoryName::PET_FOOD.match?(name)
    return @data["conversionMeasure"] == "L" if @data["constraintCode"] == "alcohol"
    return false unless [ "", "fresh", "frozen" ].include?(@data["constraintCode"])

    return true if @data["hasNutritions"] == true && nutrition_panel?

    words = name.downcase.scan(/\p{L}+/)
    return true if @data["constraintCode"].present? && words.any? { |word| FRESH.include?(word) }

    GROCERIES.include?(words.first) || name.match?(/\b(mineralinis|geriamasis|šaltinio) vanduo\b/i)
  end

  def nutrients(size)
    return {} unless @data["hasNutritions"] == true
    volume = @data["conversionMeasure"] == "L" && size[:package_volume_ml] && !size[:package_weight_grams]
    return {} unless volume || @data["conversionMeasure"] == "KG"

    values = { calories_per_100g: number(calories, 999.99) }
    NUTRIENTS.each { |field, key| values[key] = number(@nutrition[field], 100) }
    volume ? Retail::Label.by_volume(values.compact) : values.compact
  end

  private

  def nutrition_panel?
    calories.present? || %w[protein carbs fat].count { |field| number(@nutrition[field], 100) } >= 2
  end

  def calories
    @nutrition["energy"].to_s[/(?:\A|\/)\s*(\d+(?:[.,]\d+)?)\s*kcal\s*\z/i, 1]
  end

  def number(raw, max)
    text = raw.to_s.strip.tr(",", ".")
    return unless text.match?(/\A\d+(?:\.\d+)?\z/)

    value = text.to_f
    value if value <= max
  end
end
