import { labelUnit, positive, type Food } from "../foods/food"
import { meals, type Meal } from "./model"
import { isDay } from "./date"
export type Draft = {
  date: string
  meal: string
  unit: "grams" | "servings" | "millilitres"
  quantity: string
  // Only an explicit recipe shortcut follows changes to the batch weight.
  batchQuarters?: number
}
export function foodAmount(food: Food) {
  const volume = labelUnit(food) === "ml"
  const pack = positive(String(volume ? food.package_volume_ml : food.package_weight_grams))
  const serving = !volume && food.serving_name ? positive(String(food.serving_grams)) : null
  return {
    unit: volume ? "millilitres" : "grams",
    quantity: String(pack ?? serving ?? ""),
    pack,
  } as const
}

export function shareAmount(weight: number, quarters: number) {
  // Round once, from the original amount, to the nearest loggable hundredth.
  return Math.round((Math.round(weight * 100) * quarters) / 4) / 100
}

export function portionShares(weight: number, kind: "pack" | "batch") {
  if (weight < 0.04) return []
  return [
    { label: "¼", name: "Quarter " + kind },
    { label: "½", name: "Half " + kind },
    { label: "¾", name: "Three quarters of a " + kind },
    { label: "Whole", name: "Whole " + kind },
  ].map((share, index) => ({
    ...share,
    quarters: index + 1,
    quantity: shareAmount(weight, index + 1),
  }))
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
