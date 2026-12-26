import type { Food } from "../foods/food"
import { positive } from "../foods/food"
import { meals, type Meal } from "./model"
import { isDay } from "./date"
export type Draft = {
  date: string
  meal: string
  unit: "grams" | "servings" | "millilitres"
  quantity: string
}
export function asMeal(input: string | null): Meal | null {
  return meals.find((m) => m === input) ?? null
}
export function diaryQuery(search: string, log = false) {
  const params = new URLSearchParams(search)
  const day = params.get("date") ?? ""
  const meal = asMeal(params.get("meal"))
  const result = new URLSearchParams()
  if (isDay(day)) result.set("date", day)
  if (meal) result.set("meal", meal)
  if (log) result.set("log", "1")
  return result.size ? "?" + result : ""
}
export function portion(
  draft: Draft,
  food: Pick<Food, "id" | "serving_grams">,
  source: "recipe_id" | "item_id" = "item_id",
) {
  const n = positive(draft.quantity)
  if (!n || !isDay(draft.date)) return null
  const { unit } = draft
  if (unit === "servings" && !food.serving_grams) return null
  const hundredths =
    unit !== "servings"
      ? Math.round(n * 100)
      : (Math.round(n * 100) * Math.round(food.serving_grams! * 100)) / 100
  if (!Number.isInteger(hundredths) || hundredths > 9999999) return null
  const meal = asMeal(draft.meal)
  return {
    quantity: hundredths / 100,
    body: { [source]: food.id, eaten_on: draft.date, ...(meal && { meal }), [unit]: n },
  }
}
