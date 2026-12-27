import { it, expect } from "vitest"
import { changes } from "./change"
import type { Entry } from "./model"
import type { Draft } from "./portion"
import type { Food } from "../foods/food"
const entry = { grams: 120, eaten_on: "2025-03-29", meal: "lunch", recipe: { id: 5 } } as Entry
const draft: Draft = { meal: "lunch", date: "2025-03-29", quantity: "120", unit: "grams" }
it("does not reselect the source when moving or resizing a stored portion", () => {
  expect(changes(entry, { ...draft, quantity: "80,5" })).toEqual({ grams: 80.5 })
  expect(changes(entry, { ...draft, date: "2025-03-30", meal: "" })).toEqual({
    eaten_on: "2025-03-30",
    meal: null,
  })
  expect(changes(entry, draft, { id: 7 } as Food)).toEqual({ item_id: 7, recipe_id: null })
})

it("converts servings to grams for edits without rounding the saved amount", () => {
  const toasted = { ...entry, recipe: null, item: { id: 8, name: "Bread", serving_grams: 40 } }
  expect(changes(toasted, { ...draft, quantity: "3", unit: "servings" })).toEqual({})
  expect(changes(toasted, { ...draft, quantity: "1,5", unit: "servings" })).toEqual({ grams: 60 })
  expect(changes(entry, { ...draft, unit: "servings" })).toBeNull()
})
