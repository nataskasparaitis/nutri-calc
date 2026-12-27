import type { Entry } from "./model"
import type { Draft } from "./portion"
import { asMeal, portionQuantity } from "./portion"
import { positive, type Food } from "../foods/food"
import { isDay } from "./date"
export function changes(entry: Entry, draft: Draft, food?: Food) {
  const quantity = portionQuantity(draft, (entry.measure ?? entry.item)?.serving_grams)
  if (!quantity || !isDay(draft.date)) return null
  const count = positive(draft.quantity)
  const meal = asMeal(draft.meal)
  return {
    ...(draft.unit === "millilitres"
      ? entry.millilitres !== quantity && { millilitres: quantity }
      : draft.unit === "servings"
        ? entry.measure?.servings !== count && { servings: count }
        : (entry.grams !== quantity || entry.measure?.servings) && { grams: quantity }),
    ...(meal !== entry.meal && { meal }),
    ...(draft.date !== entry.eaten_on && { eaten_on: draft.date }),
    ...(food && food.id !== entry.item?.id && { item_id: food.id, recipe_id: null }),
  }
}
