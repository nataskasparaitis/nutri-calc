import { describe, expect, it } from "vitest"
import { ingredientAmount, ingredientDraft, servingChanged } from "./ingredientAmount"

it("preserves a named volume and checks its unit even when the number matches", () => {
  const size = { serving_name: "Shot", serving_millilitres: 25 }
  const line = { millilitres: 50, measure: { ...size, servings: 2 } }
  const draft = ingredientDraft(size, true, line)
  expect(ingredientAmount(draft, size, line)).toEqual({
    amount: 50,
    body: line.measure,
    unchanged: true,
  })
  expect(ingredientAmount({ unit: "millilitres", quantity: "50" }, size, line)?.unchanged).toBe(
    false,
  )
  expect(servingChanged({ serving_name: "Shot", serving_grams: 25 }, line)).toBe(true)
})

const food = {
  serving_name: "Roll",
  serving_grams: 50,
  serving_sizes: [
    { name: "Roll", grams: 50 },
    { name: "Slice", grams: 25 },
  ],
}
const line = {
  grams: 100,
  measure: { serving_name: "Slice", serving_grams: 25, servings: 4 },
}

describe("recipe ingredient measures", () => {
  it("distinguishes servings with the same total weight", () => {
    const draft = ingredientDraft(food, false, line)
    expect(draft).toEqual({ unit: "servings", servingName: "Slice", quantity: "4" })
    expect(ingredientAmount(draft, food, line)?.unchanged).toBe(true)
    const rolls = { ...draft, servingName: "Roll", quantity: "2" }
    expect(ingredientAmount(rolls, food, line)).toEqual({
      amount: 100,
      body: { serving_name: "Roll", serving_grams: 50, servings: 2 },
      unchanged: false,
    })
  })

  it("keeps the original grams when a serving changes or disappears", () => {
    for (const item of [{ serving_name: "Slice", serving_grams: 30 }, {}]) {
      expect(servingChanged(item, line)).toBe(true)
      const draft = ingredientDraft(item, false, line)
      expect(draft).toEqual({ unit: "grams", quantity: "100" })
      expect(ingredientAmount(draft, item, line)?.body).toEqual({ grams: 100 })
    }
  })

  it("does not mistake the default for a saved amount or millilitres for grams", () => {
    const draft = ingredientDraft(food, false)
    expect(ingredientAmount(draft, food)?.unchanged).toBe(false)
    expect(ingredientAmount(draft, food, { millilitres: 100 })?.unchanged).toBe(false)
    expect(ingredientAmount(draft, food, { grams: 100 })?.unchanged).toBe(true)
  })
})
