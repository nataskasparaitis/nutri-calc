import { it, expect } from "vitest"
import { changes } from "./change"
import type { Entry } from "./model"
import type { Draft } from "./portion"
const entry = { grams: 120, eaten_on: "2025-03-29", meal: "lunch", recipe: { id: 5 } } as Entry
const draft: Draft = { meal: "lunch", date: "2025-03-29", quantity: "120", unit: "grams" }
it("does not reselect the source when moving or resizing a stored portion", () => {
  expect(changes(entry, { ...draft, quantity: "80,5" })).toEqual({ grams: 80.5 })
  expect(changes(entry, { ...draft, date: "2025-03-30", meal: "" })).toEqual({
    eaten_on: "2025-03-30",
    meal: null,
  })
})

it("preserves the selected serving count independently of later label changes", () => {
  const toasted = {
    ...entry,
    recipe: null,
    item: { id: 8, name: "Bread", serving_grams: 55 },
    measure: { servings: 3, serving_grams: 40 },
  }
  expect(changes(toasted, { ...draft, quantity: "3", unit: "servings" })).toEqual({})
  expect(changes(toasted, { ...draft, quantity: "1,5", unit: "servings" })).toEqual({
    servings: 1.5,
  })
  expect(changes(toasted, draft)).toEqual({ grams: 120 })
  expect(changes(entry, { ...draft, unit: "servings" })).toBeNull()
})

it("sends a different saved measure even when the count stays unchanged", () => {
  const sizes = [
    { name: "Tomato", grams: 120 },
    { name: "Slice", grams: 20 },
  ]
  const saved = {
    ...entry,
    recipe: null,
    item: { id: 5, name: "Tomatoes" },
    measure: { serving_name: "Slice", serving_grams: 20, servings: 6, serving_sizes: sizes },
  }
  const edit = { ...draft, unit: "servings" as const, quantity: "6" }
  expect(changes(saved, { ...edit, servingName: "Slice" })).toEqual({})
  expect(changes(saved, { ...edit, servingName: "Tomato" })).toEqual({
    servings: 6,
    serving_name: "Tomato",
  })
  expect(changes(saved, { ...edit, servingName: "Unknown" })).toBeNull()
})
