import type { Entry } from "./model"
import type { Draft } from "./portion"
import { asMeal, portionQuantity } from "./portion"
import { positive } from "../foods/food"
import { isDay } from "./date"
export function changes(entry: Entry, draft: Draft) {
  const quantity = portionQuantity(draft, entry.measure ?? entry.item)
  if (!quantity || !isDay(draft.date)) return null
  const count = positive(draft.quantity)
  const meal = asMeal(draft.meal)
  const changedMeasure = draft.servingName && draft.servingName !== entry.measure?.serving_name
  return {
    ...(draft.unit === "portions"
      ? entry.portions !== quantity && { portions: quantity }
      : draft.unit === "batch_fraction"
        ? entry.batch_fraction !== quantity && { batch_fraction: quantity }
        : draft.unit === "millilitres"
          ? (entry.millilitres !== quantity || entry.measure?.servings) && { millilitres: quantity }
          : draft.unit === "servings"
            ? (entry.measure?.servings !== count || changedMeasure) && {
                servings: count,
                ...(draft.servingName && { serving_name: draft.servingName }),
              }
            : (entry.grams !== quantity || entry.measure?.servings) && { grams: quantity }),
    ...(meal !== entry.meal && { meal }),
    ...(draft.date !== entry.eaten_on && { eaten_on: draft.date }),
  }
}
