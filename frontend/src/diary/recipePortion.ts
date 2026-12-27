import { decimal, positive } from "../foods/food"
import { keys, type Nutrition } from "./model"

export type RecipeBatch = {
  version: string
  cooked_weight_grams: number | null
  ingredients: {
    item_id: number
    name: string
    grams: number
    per_100g: Nutrition
    volume_label?: {
      per_100ml: Nutrition
      package_weight_grams?: number
      package_volume_ml?: number
    }
    estimate?: import("../foods/food").Food["nutrition_estimate"]
  }[]
}
export type BatchAmounts = {
  batch_version: string
  ingredient_grams: Record<number, number>
  cooked_weight_grams?: number
}

export function loggedAmounts(id: number, batch: RecipeBatch, draft?: BatchAmounts) {
  return {
    food_log_entry_id: id,
    ...(draft ?? {
      batch_version: batch.version,
      ingredient_grams: Object.fromEntries(
        batch.ingredients.map((line) => [line.item_id, line.grams]),
      ),
    }),
  }
}
export type Adjustments = {
  grams: Record<number, string>
  cooked?: string
}
export function batchWeight(batch: RecipeBatch) {
  return (
    batch.cooked_weight_grams ??
    batch.ingredients.reduce((sum, line) => sum + Math.round(line.grams * 100), 0) / 100
  )
}

export function recalculate(batch: RecipeBatch, edits: Adjustments) {
  const cooked = edits.cooked === undefined ? batch.cooked_weight_grams : positive(edits.cooked)
  if (edits.cooked !== undefined && cooked == null) return null
  let hundredths = 0
  let changed = cooked !== batch.cooked_weight_grams
  const amounts: Record<number, number> = {}
  const total = Object.fromEntries(keys.map((k) => [k, 0])) as Nutrition
  for (const line of batch.ingredients) {
    const input = edits.grams[line.item_id]
    const grams = input === undefined ? line.grams : decimal(input)
    if (grams === null) return null
    changed ||= grams !== line.grams
    amounts[line.item_id] = grams
    if (grams === 0) continue
    hundredths += Math.round(grams * 100)
    for (const k of keys) {
      const value = line.per_100g[k]
      total[k] = value == null || total[k] == null ? null : total[k] + (value * grams) / 100
    }
  }
  if (!hundredths) return null
  return {
    weight_grams: cooked ?? hundredths / 100,
    total,
    body: changed
      ? {
          ingredient_grams: amounts,
          batch_version: batch.version,
          ...(cooked != null && { cooked_weight_grams: cooked }),
        }
      : undefined,
  }
}

export function portionNutrition(batch: { total: Nutrition; weight_grams: number }, grams: number) {
  const values = { ...batch.total }
  for (const key of keys) {
    const total = values[key]
    if (total == null) continue
    // Keep half-hundredth ties from rounding down due to binary floating point.
    const scaled = (total * grams * 100) / batch.weight_grams
    values[key] = Math.round(scaled + scaled * Number.EPSILON) / 100
  }
  return values
}
