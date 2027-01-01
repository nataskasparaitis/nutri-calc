import type { ServingSource } from "../foods/servings"
import type { RecipeImages } from "../recipes/RecipePhoto"
import type { Page } from "../api/client"
export const keys = ["calories", "protein", "carbohydrate", "fat", "salt"] as const
export type Nutrient = (typeof keys)[number]
export const names = {
  calories: "Energy",
  protein: "Protein",
  carbohydrate: "Carbs",
  fat: "Fat",
  salt: "Salt",
}
export type Nutrition = Record<Nutrient, number | null>
export type Daily = {
  date: string
  nutrition: Record<Nutrient, { consumed: number; remaining: number | null; goal: number | null }>
  missing_counts: Record<Nutrient, number>
  unknown_entries: number
}
export const meals = ["breakfast", "lunch", "dinner", "snack"] as const
export type Meal = (typeof meals)[number]
export const mealName = (meal: string | null) =>
  meal ? meal.charAt(0).toUpperCase() + meal.slice(1) : "Unassigned"
type Source = { id: number; name: string }
type PortionSize =
  | { portions: number; grams?: never; millilitres?: never; batch_fraction?: never }
  | { portions?: never; grams: number; millilitres?: never; batch_fraction?: never }
  | { portions?: never; grams?: never; millilitres: number; batch_fraction?: never }
  | { portions?: never; grams?: never; millilitres?: never; batch_fraction: number }
export type SavedPortion = PortionSize & {
  batch_weight_grams?: number | null
  estimated?: boolean
  menu_yield?: number
  menu_components?: {
    item_id: number
    name: string
    grams?: number
    millilitres?: number
    portions?: number
  }[]
  measure?: ServingSource & {
    servings?: number
    package_weight_grams?: number
    package_volume_ml?: number
  }
}
export type Entry = SavedPortion & {
  basis?: { weight: number | null; totals: Nutrition }
  batch?: import("./recipePortion").RecipeBatch
  id: number
  eaten_on: string
  meal: Meal | null
  nutrition: Nutrition | null
  item: (Source & Partial<import("../foods/food").Food>) | null
  recipe: (Source & RecipeImages) | null
}
export const entryName = (entry: Entry) =>
  entry.item?.name ?? entry.recipe?.name ?? "Unavailable source"
export type Entries = { food_log_entries: Entry[]; pagination: Page }
export const dailyPath = (id: number, day: string) => "users/" + id + "/nutrition/daily?date=" + day
export const entriesForDay = (id: number, day: string) =>
  "users/" + id + "/food_log_entries?eaten_on=" + day
export const entriesPath = (id: number, day: string, page: number) =>
  entriesForDay(id, day) + "&page=" + page
export const amount = (value: number | null | undefined, unit = "g") =>
  value == null ? "Unknown" : value + " " + unit

export function missing(values: Nutrition | null) {
  return keys
    .filter((k) => values?.[k] == null)
    .map((k) => names[k])
    .join(", ")
}
