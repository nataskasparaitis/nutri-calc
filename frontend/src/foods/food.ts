import type { Pack } from "../prices/format"
import type { Nutrient, Nutrition } from "../diary/model"
import { keys } from "../diary/model"
export type Label = Record<`${Nutrient}_per_100g`, number | null>
export type Food = Label &
  Pack & {
    id: number
    name: string
    creator_id: number | null
    image_url: string | null
    barcode?: string
    serving_name?: string
    serving_grams?: number
  }
export function perHundred(food: Food): Nutrition {
  return Object.fromEntries(keys.map((key) => [key, food[`${key}_per_100g`]])) as Nutrition
}
export function decimal(input: string) {
  if (!/^\d{1,5}([.,]\d{1,2})?$/.test(input)) return null
  return Number(input.replace(",", "."))
}
export function positive(input: string) {
  const value = decimal(input)
  return value && value > 0 ? value : null
}
