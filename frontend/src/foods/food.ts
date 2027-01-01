import type { ServingSource } from "./servings"
import type { Pack } from "../prices/format"
import type { Nutrient, Nutrition } from "../diary/model"
import { keys, missing } from "../diary/model"
export type Label = Record<`${Nutrient}_per_100g`, number | null>
type VolumeLabel = Partial<Record<`${Nutrient}_per_100ml`, number | null>>
export function labelUnit(food: VolumeLabel & Partial<Label> & Pack & ServingSource) {
  if (keys.some((key) => food[`${key}_per_100ml`] != null)) return "ml"
  const volumeOnly = food.package_volume_ml && !food.package_weight_grams
  return (food.serving_millilitres || volumeOnly) &&
    keys.every((key) => food[`${key}_per_100g`] == null)
    ? "ml"
    : "g"
}
export type Food = Label &
  Partial<Record<`${Nutrient}_per_portion`, number | null>> &
  ServingSource &
  VolumeLabel &
  Pack & {
    id: number
    category?: string
    restaurant?: string
    menu_url?: string
    menu_choices?: Food[]
    menu_assortment?: boolean
    menu_basis?: "grams"
    menu_note?: string
    menu_estimate?: boolean
    favorite_count?: number
    ingredient_version?: string
    name: string
    creator_id: number | null
    image_url: string | null
    barcode?: string
    nutrition_estimate?: { name: string; url: string }
  }
export function perHundred(food: Food): Nutrition {
  const unit = labelUnit(food)
  return Object.fromEntries(
    keys.map((key) => [key, food[`${key}_per_100${unit}`] ?? null]),
  ) as Nutrition
}
export function portionMenu(food: Food) {
  return !!food.restaurant && food.menu_basis !== "grams"
}
export function labelValues(food: Food): Nutrition {
  if (!portionMenu(food)) return perHundred(food)
  return Object.fromEntries(
    keys.map((key) => [key, food[`${key}_per_portion`] ?? null]),
  ) as Nutrition
}
export function menuQuality(food: Food) {
  const values = labelValues(food)
  if (keys.every((key) => values[key] == null)) return ""
  const gaps = missing(values)
  return [food.menu_estimate && "Estimated nutrition", gaps && "Missing " + gaps]
    .filter(Boolean)
    .join(" · ")
}
export function foodNutrition(food: Food, quantity: number): Nutrition {
  const values = labelValues(food)
  // Label and amount each have two decimal places. Multiply as integers
  // so half-centigram ties round up just as they do in the saved diary.
  const hundredths = Math.round(quantity * 100)
  for (const key of keys) {
    const value = values[key]
    if (value != null)
      values[key] =
        Math.round((Math.round(value * 100) * hundredths) / (portionMenu(food) ? 100 : 10000)) / 100
  }
  return values
}

export function decimal(input: string) {
  if (!/^\d{1,5}([.,]\d{1,2})?$/.test(input)) return null
  return Number(input.replace(",", "."))
}
export function positive(input: string) {
  const value = decimal(input)
  return value && value > 0 ? value : null
}
