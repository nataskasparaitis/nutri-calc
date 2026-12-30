import { decimal, positive } from "../foods/food"
import { servingWeight, type ServingSize } from "../foods/servings"
import { keys, type Nutrition } from "./model"
import { servingAmount, servingCount, shareAmount, type Draft } from "./portion"

type NamedAmount = { serving_name: string; servings: number }

export type RecipeBatch = {
  version: string
  cooked_weight_grams: number | null
  ingredients: ({
    item_id: number
    name: string
    extra?: boolean
    pendingVersion?: string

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
        serving_sizes?: ServingSize[]
        measure?: NamedAmount & { serving_grams: number }
        millilitres?: never
        per_100ml?: never
        grams_per_ml?: never
      }
    | {
        grams?: never
        per_100g?: never
        serving_sizes?: never
        measure?: never
        millilitres: number
        per_100ml: Nutrition
        grams_per_ml: number | null
      }
  ))[]
}
export type BatchIngredient = RecipeBatch["ingredients"][number]
export type BatchAmounts = {
  batch_version: string
  ingredient_grams?: Record<number, number>
  ingredient_millilitres?: Record<number, number>
  ingredient_servings?: Record<number, NamedAmount>
  extra_ingredients?: Record<number, string>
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
export type IngredientInput = string | { name: string; count: string; previousGrams?: number }
export type Adjustments = {
  amounts: Record<number, IngredientInput>
  extras?: BatchIngredient[]
  removed?: number[]
  cooked?: string
}

export function adjustedPortion(draft: Draft, weight: number | null | undefined): Draft {
  if (draft.unit !== "grams") return draft
  if (weight === null) {
    // A liquid with no known weight can only be logged as a share of the batch.
    return {
      ...draft,
      unit: "batch_fraction",
      quantity: draft.quarters ? String(draft.quarters / 4) : "",
    }
  }
  return weight && draft.quarters
    ? { ...draft, quantity: String(shareAmount(weight, draft.quarters)) }
    : draft
}
export function ingredientAmount(line: BatchIngredient) {
  return line.millilitres ?? line.grams
}

export function ingredientInput(line: BatchIngredient): IngredientInput {
  return line.measure
    ? { name: line.measure.serving_name, count: String(line.measure.servings) }
    : String(ingredientAmount(line))
}

export function resolveIngredient(line: BatchIngredient, input: IngredientInput) {
  if (typeof input === "string") return { amount: decimal(input) }
  const grams = servingWeight(line, input.name)
  const count = decimal(input.count)
  if (!grams || count === null) return { amount: null }
  return {
    amount: count === 0 ? 0 : servingAmount(count, grams),
    measure: { serving_name: input.name, servings: count },
  }
}

export function switchMeasure(
  line: BatchIngredient,
  input: IngredientInput,
  size?: ServingSize,
): IngredientInput {
  // Keep the last exact amount if the new measure cannot represent it.
  const previous = typeof input === "string" ? undefined : input.previousGrams
  const grams = resolveIngredient(line, input).amount ?? previous ?? ingredientAmount(line)
  if (!size) return String(grams)
  const count = grams === 0 ? 0 : servingCount(grams, size.grams)
  return count === null
    ? { name: size.name, count: "", previousGrams: grams }
    : { name: size.name, count: String(count) }
}

function amountMaps(
  batch: RecipeBatch,
  amounts: Record<number, number>,
  servings: Record<number, NamedAmount> = {},
) {
  const grams: Record<number, number> = {}
  const volumes: Record<number, number> = {}
  const extras: Record<number, string> = {}
  for (const line of batch.ingredients) {
    if (line.pendingVersion) extras[line.item_id] = line.pendingVersion
    if (servings[line.item_id]) continue
    const map = line.millilitres == null ? grams : volumes
    map[line.item_id] = amounts[line.item_id] ?? ingredientAmount(line)
  }
  return {
    ...(Object.keys(grams).length > 0 && { ingredient_grams: grams }),
    ...(Object.keys(volumes).length > 0 && { ingredient_millilitres: volumes }),
    ...(Object.keys(servings).length > 0 && { ingredient_servings: servings }),
    ...(Object.keys(extras).length > 0 && { extra_ingredients: extras }),
  }
}

export function batchWeight(batch: RecipeBatch) {
  return recalculate(batch, { amounts: {} })?.weight_grams ?? undefined
}

export function recalculate(batch: RecipeBatch, edits: Adjustments) {
  if (edits.extras?.length)
    batch = { ...batch, ingredients: [...batch.ingredients, ...edits.extras] }
  const cooked = edits.cooked === undefined ? batch.cooked_weight_grams : positive(edits.cooked)
  if (edits.cooked !== undefined && cooked == null) return null
  let hundredths = 0
  let unweighed = false
  let used = false
  let changed = !!edits.extras?.length || cooked !== batch.cooked_weight_grams
  const amounts: Record<number, number> = {}
  const servings: Record<number, NamedAmount> = {}
  const total = Object.fromEntries(keys.map((k) => [k, 0])) as Nutrition
  for (const line of batch.ingredients) {
    const input = edits.removed?.includes(line.item_id)
      ? "0"
      : (edits.amounts[line.item_id] ?? ingredientInput(line))
    const { amount, measure } = resolveIngredient(line, input)
    if (amount === null) return null
    changed ||=
      amount !== ingredientAmount(line) || measure?.serving_name !== line.measure?.serving_name
    if (measure) servings[line.item_id] = measure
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
    batch,
    estimated: batch.ingredients.some((line) => line.estimate && amounts[line.item_id]),
    weight_grams: cooked ?? (unweighed ? null : hundredths / 100),
    quantities: amounts,
    total,
    body: changed
      ? {
          ...amountMaps(batch, amounts, servings),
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
