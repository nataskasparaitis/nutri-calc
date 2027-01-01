import { servingQuantity, type ServingSource } from "../foods/servings"
import { labelUnit, portionMenu, positive, type Food } from "../foods/food"
import { meals, type Meal } from "./model"
import { isDay } from "./date"
export type AmountDraft = {
  unit: "grams" | "portions" | "servings" | "millilitres" | "batch_fraction"
  quantity: string
  servingName?: string
  // An explicit choice can have the same weight as the 100 g default.
  quarters?: number
}
export type Draft = AmountDraft & { date: string; meal: string }
export const defaultAmount = "100"
export function foodAmount(food: Food) {
  if (portionMenu(food)) return { unit: "portions", quantity: "1", pack: null } as const
  const volume = labelUnit(food) === "ml"
  const pack = positive(String(volume ? food.package_volume_ml : food.package_weight_grams))
  return {
    unit: volume ? "millilitres" : "grams",
    quantity: defaultAmount,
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
export function servingAmount(count: number, size: number) {
  const hundredths = (Math.round(count * 100) * Math.round(size * 100)) / 100
  return Number.isInteger(hundredths) && hundredths > 0 && hundredths <= 9999999
    ? hundredths / 100
    : null
}

export function servingCount(amount: number, size: number) {
  const count = Math.round((100 * amount) / size) / 100
  return positive(String(count)) && servingAmount(count, size) === amount ? count : null
}

export function portionQuantity(draft: AmountDraft, source?: ServingSource | null) {
  const n = positive(draft.quantity)
  if (draft.unit === "batch_fraction" && n && n > 1) return null
  if (draft.unit !== "servings") return n
  const size = servingQuantity(source, draft.servingName)
  return n && size ? servingAmount(n, size) : null
}

export function portion(
  draft: Draft,
  food: Pick<Food, "id"> & ServingSource,
  source: "recipe_id" | "item_id" = "item_id",
) {
  const n = positive(draft.quantity)
  if (!n || !isDay(draft.date)) return null
  const { unit } = draft
  const quantity = portionQuantity(draft, food)
  if (!quantity) return null
  const meal = asMeal(draft.meal)
  return {
    quantity,
    body: {
      [source]: food.id,
      eaten_on: draft.date,
      ...(meal && { meal }),
      [unit]: n,
      ...(unit === "servings" && draft.servingName && { serving_name: draft.servingName }),
    },
  }
}
