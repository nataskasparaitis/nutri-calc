import type { Entry } from "./model"
import type { Draft } from "./portion"
import { asMeal } from "./portion"
import { positive, type Food } from "../foods/food"
import { isDay } from "./date"
export function changes(entry: Entry, draft: Draft, food?: Food) {
  const grams = positive(draft.quantity)
  if (!grams || !isDay(draft.date)) return null
  const meal = asMeal(draft.meal)
  return {
    ...(entry.grams !== grams && { grams }),
    ...(meal !== entry.meal && { meal }),
    ...(draft.date !== entry.eaten_on && { eaten_on: draft.date }),
    ...(food && food.id !== entry.item?.id && { item_id: food.id, recipe_id: null }),
  }
}
