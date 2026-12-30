import { defaultAmount, portionQuantity, type AmountDraft } from "../diary/portion"
import { positive } from "../foods/food"
import { servingWeight, type ServingSource } from "../foods/servings"

type Measure = { serving_name: string; serving_grams: number; servings: number }
export type IngredientAmount =
  | { grams: number; millilitres?: never; measure?: Measure }
  | { millilitres: number; grams?: never; measure?: never }

export function servingChanged(item: ServingSource, line?: IngredientAmount) {
  const saved = line?.measure
  return !!saved && servingWeight(item, saved.serving_name) !== saved.serving_grams
}

export function ingredientDraft(
  item: ServingSource,
  volumeLabel: boolean,
  line?: IngredientAmount,
): AmountDraft {
  if (line?.measure && !servingChanged(item, line)) {
    return {
      unit: "servings",
      servingName: line.measure.serving_name,
      quantity: String(line.measure.servings),
    }
  }
  return {
    unit: (line ? line.millilitres != null : volumeLabel) ? "millilitres" : "grams",
    quantity: line ? String(line.millilitres ?? line.grams) : defaultAmount,
  }
}

export function ingredientAmount(draft: AmountDraft, item: ServingSource, line?: IngredientAmount) {
  const amount = portionQuantity(draft, item)
  if (!amount) return null
  if (draft.unit === "millilitres")
    return { amount, body: { millilitres: amount }, unchanged: line?.millilitres === amount }
  if (draft.unit === "grams")
    return { amount, body: { grams: amount }, unchanged: !line?.measure && line?.grams === amount }

  const name = draft.servingName ?? item.serving_name
  const weight = servingWeight(item, name)
  const count = positive(draft.quantity)
  if (draft.unit !== "servings" || !name || !weight || !count) return null
  const saved = line?.measure
  return {
    amount,
    body: { servings: count, serving_name: name, serving_grams: weight },
    unchanged:
      saved?.serving_name === name && saved.serving_grams === weight && saved.servings === count,
  }
}
