import { expect, it } from "vitest"
import {
  loggedAmounts,
  batchWeight,
  portionNutrition,
  recalculate,
  type RecipeBatch,
} from "./recipePortion"
const label = { calories: 120, protein: 17, carbohydrate: 3, fat: 4, salt: 0 }
const batch: RecipeBatch = {
  version: "saved",
  cooked_weight_grams: null,
  ingredients: [
    { item_id: 1, name: "Varškė", grams: 200, per_100g: label },
    {
      item_id: 2,
      name: "Aviečių uogienė",
      grams: 80,
      per_100g: { ...label, calories: 250, salt: null },
    },
  ],
}
it("adjusts just this portion and keeps the original amounts available", () => {
  const adjusted = recalculate(batch, { grams: { 2: "60" } })!
  expect(adjusted.weight_grams).toBe(260)
  expect(adjusted.body).toEqual({ batch_version: "saved", ingredient_grams: { 1: 200, 2: 60 } })
  expect(portionNutrition(adjusted, 130)).toMatchObject({ calories: 195, salt: null })
  expect(batchWeight(batch)).toBe(280)
  expect(recalculate(batch, { grams: { 2: "80,00" } })?.body).toBeUndefined()
})
it("preserves cooked yield, supports an updated yield and omits unused unknowns", () => {
  const cooked = { ...batch, cooked_weight_grams: 230 }
  expect(batchWeight(cooked)).toBe(230)
  expect(recalculate(cooked, { grams: { 2: "60,5" } })?.weight_grams).toBe(230)
  const adjusted = recalculate(cooked, { grams: { 2: "0" }, cooked: "120" })!
  expect(portionNutrition(adjusted, 60)).toMatchObject({ calories: 120, salt: 0 })
  expect(adjusted.body?.cooked_weight_grams).toBe(120)
})
it("rounds the portion only after scaling unrounded ingredient totals", () => {
  const ingredient = { item_id: 1, name: "Rice", grams: 99.9, per_100g: { ...label, fat: 2.01 } }
  const preview = recalculate({ ...batch, ingredients: [ingredient] }, { grams: {} })!
  expect(portionNutrition(preview, 99.9).fat).toBe(2.01)
  expect(portionNutrition(preview, 49.95).fat).toBe(1)
  expect(portionNutrition(preview, 50).fat).toBe(1.01)
})
it("prevents invalid, empty or over-precise batches", () => {
  expect(recalculate(batch, { grams: { 1: "0", 2: "0" } })).toBeNull()
  for (const v of ["", "-2", "0.001", "1e4", "100000"]) {
    expect(recalculate(batch, { grams: { 1: v } })).toBeNull()
    expect(recalculate(batch, { grams: {}, cooked: v })).toBeNull()
  }
  expect(recalculate(batch, { grams: { 1: "1,10", 2: "0.20" } })?.weight_grams).toBe(1.3)
})
it("sends a diary entry's original amounts until this draft overrides them", () => {
  const stored = { ...batch, cooked_weight_grams: 210 }
  expect(loggedAmounts(9, stored)).toEqual({
    food_log_entry_id: 9,
    batch_version: "saved",
    ingredient_grams: { 1: 200, 2: 80 },
  })
  const edit = recalculate(stored, { grams: { 2: "0" }, cooked: "180" })!
  expect(loggedAmounts(9, stored, edit.body)).toEqual({
    food_log_entry_id: 9,
    batch_version: "saved",
    ingredient_grams: { 1: 200, 2: 0 },
    cooked_weight_grams: 180,
  })
  expect(stored.ingredients[1]?.grams).toBe(80)
})

it("separates liquid and weighed amounts and never assumes that ml are grams", () => {
  const juice = {
    item_id: 3,
    name: "Juice",
    millilitres: 150,
    per_100ml: label,
    grams_per_ml: null,
  }
  const mixed: RecipeBatch = { ...batch, ingredients: [batch.ingredients[0]!, juice] }
  const preview = recalculate(mixed, { grams: { 3: "100" } })!
  expect(preview.weight_grams).toBeNull()
  expect(preview.body).toEqual({
    batch_version: "saved",
    ingredient_grams: { 1: 200 },
    ingredient_millilitres: { 3: 100 },
  })
  expect(portionNutrition(preview, 100).calories).toBeNull()
  expect(portionNutrition(preview, 0.25, true).calories).toBe(90)
  expect(recalculate(mixed, { grams: { 3: "0" } })?.weight_grams).toBe(200)
  const converted = { ...mixed, ingredients: [{ ...juice, grams_per_ml: 1.2 }] }
  expect(batchWeight(converted)).toBe(180)
  expect(loggedAmounts(1, converted)).not.toHaveProperty("ingredient_grams")
})
