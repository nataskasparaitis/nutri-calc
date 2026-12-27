import { decimal, positive } from "../foods/food"
import { keys, type Nutrition } from "./model"

export type RecipeBatch = {
  version: string
  cooked_weight_grams: number | null
  ingredients: ({
    item_id: number
    name: string

    volume_label?: {
      per_100ml: Nutrition
      package_weight_grams?: number
      package_volume_ml?: number
    }
    estimate?: import("../foods/food").Food["nutrition_estimate"]
  } & (
    | {
        grams: number
        per_100g: Nutrition
        millilitres?: never
        per_100ml?: never
        grams_per_ml?: never
      }
    | {
        grams?: never
        per_100g?: never
        millilitres: number
        per_100ml: Nutrition
        grams_per_ml: number | null
      }
  ))[]
}
export type BatchAmounts = {
  batch_version: string
  ingredient_grams?: Record<number, number>
  ingredient_millilitres?: Record<number, number>
  cooked_weight_grams?: number
}

export function loggedAmounts(id: number, batch: RecipeBatch, draft?: BatchAmounts) {
  return {
    food_log_entry_id: id,
    ...(draft ?? {
      batch_version: batch.version,
      ...amountMaps(batch, {}),
    }),
  }
}
export type Adjustments = {
  grams: Record<number, string>
  cooked?: string
}
export function ingredientAmount(line: RecipeBatch["ingredients"][number]) {
  return line.millilitres ?? line.grams
}
function amountMaps(batch: RecipeBatch, amounts: Record<number, number>) {
  const grams: Record<number, number> = {}
  const volumes: Record<number, number> = {}
  for (const line of batch.ingredients) {
    const map = line.millilitres == null ? grams : volumes
    map[line.item_id] = amounts[line.item_id] ?? ingredientAmount(line)
  }
  return {
    ...(Object.keys(grams).length > 0 && { ingredient_grams: grams }),
    ...(Object.keys(volumes).length > 0 && { ingredient_millilitres: volumes }),
  }
}

export function batchWeight(batch: RecipeBatch) {
  return recalculate(batch, { grams: {} })?.weight_grams ?? undefined
}

export function recalculate(batch: RecipeBatch, edits: Adjustments) {
  const cooked = edits.cooked === undefined ? batch.cooked_weight_grams : positive(edits.cooked)
  if (edits.cooked !== undefined && cooked == null) return null
  let hundredths = 0
  let unweighed = false
  let used = false
  let changed = cooked !== batch.cooked_weight_grams
  const amounts: Record<number, number> = {}
  const total = Object.fromEntries(keys.map((k) => [k, 0])) as Nutrition
  for (const line of batch.ingredients) {
    const input = edits.grams[line.item_id]
    const initial = line.millilitres ?? line.grams
    const amount = input === undefined ? initial : decimal(input)
    if (amount === null) return null
    changed ||= amount !== initial
    amounts[line.item_id] = amount
    if (amount === 0) continue
    used = true
    if (line.millilitres != null && !line.grams_per_ml) unweighed = true
    else hundredths += Math.round(amount * (line.grams_per_ml ?? 1) * 100)
    for (const k of keys) {
      const value = (line.per_100ml ?? line.per_100g)[k]
      total[k] = value == null || total[k] == null ? null : total[k] + (value * amount) / 100
    }
  }
  if (!used) return null
  return {
    weight_grams: cooked ?? (unweighed ? null : hundredths / 100),
    total,
    body: changed
      ? {
          ...amountMaps(batch, amounts),
          batch_version: batch.version,
          ...(cooked != null && { cooked_weight_grams: cooked }),
        }
      : undefined,
  }
}

export function portionNutrition(
  batch: { total: Nutrition; weight_grams: number | null },
  grams: number,
  fraction = false,
) {
  const denominator = fraction ? 1 : batch.weight_grams
  const values = { ...batch.total }
  for (const key of keys) {
    const total = values[key]
    if (!denominator || total == null) {
      values[key] = null
      continue
    }
    // Keep half-hundredth ties from rounding down due to binary floating point.
    const scaled = (total * grams * 100) / denominator
    values[key] = Math.round(scaled + scaled * Number.EPSILON) / 100
  }
  return values
}
