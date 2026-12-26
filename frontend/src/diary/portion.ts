import { labelUnit, positive, type Food } from "../foods/food"
import { meals, type Meal } from "./model"
import { isDay } from "./date"
export type Draft = {
  date: string
  meal: string
  unit: "grams" | "servings" | "millilitres"
  quantity: string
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

export function packShares(pack: number) {
  // Round each fraction of the original pack to the nearest loggable hundredth.
  const hundredths = Math.round(pack * 100)
  if (hundredths < 4) return []
  return [
    { label: "¼", name: "Quarter pack" },
    { label: "½", name: "Half pack" },
    { label: "¾", name: "Three quarters of a pack" },
    { label: "Whole", name: "Whole pack" },
  ].map((share, index) => ({
    ...share,
    quantity: Math.round((hundredths * (index + 1)) / 4) / 100,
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
