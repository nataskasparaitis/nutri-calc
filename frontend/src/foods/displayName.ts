import { amount } from "../diary/model"
import { pack as formatPack, type Pack } from "../prices/format"
import type { Food } from "./food"

// Only remove a size when the card's pack line represents the same quantity.
export function displayName(name: string, pack: Pack) {
  const pair = /^(.*?)[,\s]+(\d+(?:[.,]\d+)?)\s*ml\s*\/\s*(\d+(?:[.,]\d+)?)\s*g\.?\s*$/iu.exec(name)
  if (pair) {
    const [, title, volume, weight] = pair
    if (
      title?.trim() &&
      !/(?:\d\s*[x×*/–-]|\d\s*(?:kg|g|ml|l))\s*$/iu.test(title) &&
      Number(volume?.replace(",", ".")) === pack.package_volume_ml &&
      Number(weight?.replace(",", ".")) === pack.package_weight_grams
    )
      return title.trim()
    return name
  }
  const match = /^(.*?)[,\s]+(\d+(?:[.,]\d+)?)\s*(kg|g|ml|l|vnt|pcs)\.?\s*$/iu.exec(name)
  if (!match) return name
  const prefix = match[1]?.trim()
  if (!prefix || /(?:[×*/]|\d\s*[-–])$/.test(prefix)) return name
  // A final x can be part of a word (ARIMEX) or a pack multiplier (4x or 4 x).
  if (/(?:^|[^\p{L}\p{M}])x$/iu.test(prefix)) return name
  const value = Number(match[2]?.replace(",", "."))
  const unit = match[3]?.toLowerCase()
  const expected =
    unit === "g" || unit === "kg"
      ? pack.package_weight_grams
      : unit === "ml" || unit === "l"
        ? pack.package_volume_ml
        : pack.package_count
  const scale = unit === "kg" || unit === "l" ? 1000 : 1
  return expected && Math.abs(value * scale - expected) < 1e-8 ? prefix : name
}

type CardDetails = Pack &
  Pick<
    Food,
    | "restaurant"
    | "menu_basis"
    | "menu_estimate"
    | "calories_per_portion"
    | "calories_per_100ml"
    | "calories_per_100g"
    | "serving_name"
    | "serving_grams"
    | "serving_millilitres"
    | "serving_sizes"
    | "nutrition_estimate"
  >

export function foodSummary(food: CardDetails) {
  const size = formatPack(food, "")
  if (food.restaurant && food.menu_basis !== "grams")
    return [
      size,
      food.menu_estimate && "Estimated",
      food.calories_per_portion != null &&
        amount(food.calories_per_portion, "kcal") + " per portion",
    ]
      .filter(Boolean)
      .join(" · ")
  const calories = food.calories_per_100ml ?? food.calories_per_100g
  if (calories == null) return size
  const energy =
    amount(calories, "kcal") + (food.calories_per_100ml != null ? " per 100 ml" : " per 100 g")
  const quantity = food.serving_millilitres ?? food.serving_grams
  const serving = food.serving_sizes?.length
    ? food.serving_sizes.length + " serving sizes"
    : food.serving_name && quantity
      ? food.serving_name + " (" + amount(quantity, food.serving_millilitres ? "ml" : "g") + ")"
      : null
  return [size, (food.nutrition_estimate || food.menu_estimate) && "Estimated", energy, serving]
    .filter(Boolean)
    .join(" · ")
}

const counts = new Intl.NumberFormat("en-GB")
export function foodCount(count: number) {
  return counts.format(count) + (count === 1 ? " food" : " foods")
}
