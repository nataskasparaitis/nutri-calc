import { defaultAmount, portionQuantity, type AmountDraft } from "../diary/portion"
import { positive } from "../foods/food"
import {
  servingSizes,
  servingMeasure,
  type ServingSource,
  type ServingMeasure,
} from "../foods/servings"

export type IngredientAmount = { measure?: ServingMeasure } & (
  { grams: number; millilitres?: never } | { millilitres: number; grams?: never }
)

export function servingChanged(item: ServingSource, line?: IngredientAmount) {
  const saved = line?.measure
  if (!saved) return false
  const size = servingSizes(item).find((s) => s.name === saved.serving_name)
  return (
    !size || size.grams !== saved.serving_grams || size.millilitres !== saved.serving_millilitres
  )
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
    return {
      amount,
      body: { millilitres: amount },
      unchanged: !line?.measure && line?.millilitres === amount,
    }
  if (draft.unit === "grams")
    return { amount, body: { grams: amount }, unchanged: !line?.measure && line?.grams === amount }

  const name = draft.servingName ?? item.serving_name
  const size = servingSizes(item).find((s) => s.name === name)
  const count = positive(draft.quantity)
  if (draft.unit !== "servings" || !name || !size || !count) return null
  const saved = line?.measure
  return {
    amount,
    body: servingMeasure(size, count),
    unchanged:
      saved?.serving_name === name && !servingChanged(item, line) && saved.servings === count,
  }
}
