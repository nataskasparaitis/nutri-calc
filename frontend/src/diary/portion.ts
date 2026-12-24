import type { Food } from "../foods/food"
import { positive } from "../foods/food"
import { meals, type Meal } from "./model"
import { isDay } from "./date"
export type Draft = { date: string; meal: string; unit: "grams" | "servings"; quantity: string }
export function asMeal(input: string | null): Meal | null {
  return meals.find((m) => m === input) ?? null
}
export function portion(draft: Draft, food: Food) {
  const n = positive(draft.quantity)
  if (!n || !isDay(draft.date)) return null
  const { unit } = draft
  if (unit === "servings" && !food.serving_grams) return null
  const hundredths =
    unit === "grams"
      ? Math.round(n * 100)
      : (Math.round(n * 100) * Math.round(food.serving_grams! * 100)) / 100
  if (!Number.isInteger(hundredths) || hundredths > 9999999) return null
  const meal = asMeal(draft.meal)
  return {
    grams: hundredths / 100,
    body: { item_id: food.id, eaten_on: draft.date, ...(meal && { meal }), [unit]: n },
  }
}
