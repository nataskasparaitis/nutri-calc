import { it, expect } from "vitest"
import { portion, type Draft } from "./portion"
import type { Food } from "../foods/food"
const food = { id: 3, serving_grams: 12.5 } as Food
const draft: Draft = { date: "2026-03-29", meal: "lunch", unit: "servings", quantity: "2" }
it("sends one source and measure while previewing weight", () => {
  expect(portion(draft, food)).toEqual({
    quantity: 25,
    body: { item_id: 3, eaten_on: draft.date, meal: "lunch", servings: 2 },
  })
  expect(portion({ ...draft, meal: "", quantity: "3,4", unit: "grams" }, food)?.body).toEqual({
    item_id: 3,
    eaten_on: draft.date,
    grams: 3.4,
  })
})
it("refuses ambiguous, missing and overprecise portions", () => {
  for (const quantity of ["0.01", "100000", "1,0.2", "-1", "8000"])
    expect(portion({ ...draft, quantity }, food)).toBeNull()
  expect(portion(draft, { id: 5 } as Food)).toBeNull()
})
