import { expect, it } from "vitest"
import {
  adjustedPortion,
  loggedAmounts,
  batchWeight,
  portionNutrition,
  recalculate,
  switchMeasure,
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
  const adjusted = recalculate(batch, { amounts: { 2: "60" } })!
  expect(adjusted.weight_grams).toBe(260)
  expect(adjusted.body).toEqual({ batch_version: "saved", ingredient_grams: { 1: 200, 2: 60 } })
  expect(portionNutrition(adjusted, 130)).toMatchObject({ calories: 195, salt: null })
  expect(batchWeight(batch)).toBe(280)
  expect(recalculate(batch, { amounts: { 2: "80,00" } })?.body).toBeUndefined()
})
it("preserves cooked yield, supports an updated yield and omits unused unknowns", () => {
  const cooked = { ...batch, cooked_weight_grams: 230 }
  expect(batchWeight(cooked)).toBe(230)
  expect(recalculate(cooked, { amounts: { 2: "60,5" } })?.weight_grams).toBe(230)
  const adjusted = recalculate(cooked, { amounts: { 2: "0" }, cooked: "120" })!
  expect(portionNutrition(adjusted, 60)).toMatchObject({ calories: 120, salt: 0 })
  expect(adjusted.body?.cooked_weight_grams).toBe(120)
})
it("rounds the portion only after scaling unrounded ingredient totals", () => {
  const ingredient = { item_id: 1, name: "Rice", grams: 99.9, per_100g: { ...label, fat: 2.01 } }
  const preview = recalculate({ ...batch, ingredients: [ingredient] }, { amounts: {} })!
  expect(portionNutrition(preview, 99.9).fat).toBe(2.01)
  expect(portionNutrition(preview, 49.95).fat).toBe(1)
  expect(portionNutrition(preview, 50).fat).toBe(1.01)
})
it("prevents invalid, empty or over-precise batches", () => {
  expect(recalculate(batch, { amounts: { 1: "0", 2: "0" } })).toBeNull()
  for (const v of ["", "-2", "0.001", "1e4", "100000"]) {
    expect(recalculate(batch, { amounts: { 1: v } })).toBeNull()
    expect(recalculate(batch, { amounts: {}, cooked: v })).toBeNull()
  }
  expect(recalculate(batch, { amounts: { 1: "1,10", 2: "0.20" } })?.weight_grams).toBe(1.3)
})
it("sends a diary entry's original amounts until this draft overrides them", () => {
  const stored = { ...batch, cooked_weight_grams: 210 }
  expect(loggedAmounts(9, stored)).toEqual({
    food_log_entry_id: 9,
    batch_version: "saved",
    ingredient_grams: { 1: 200, 2: 80 },
  })
  const edit = recalculate(stored, { amounts: { 2: "0" }, cooked: "180" })!
  expect(loggedAmounts(9, stored, edit.body)).toEqual({
    food_log_entry_id: 9,
    batch_version: "saved",
    ingredient_grams: { 1: 200, 2: 0 },
    cooked_weight_grams: 180,
  })
  expect(stored.ingredients[1]?.grams).toBe(80)
})

it("keeps serving choices for the log while calculating portions from exact grams", () => {
  const slice = { name: "Slice", grams: 25 }
  const line = {
    item_id: 1,
    name: "Bread",
    grams: 100,
    per_100g: label,
    serving_sizes: [slice, { name: "Loaf", grams: 300 }],
    measure: { serving_name: "Slice", servings: 4, serving_grams: 25 },
  }
  const toast = { ...batch, ingredients: [line, batch.ingredients[1]!] }
  expect(recalculate(toast, { amounts: {} })?.body).toBeUndefined()
  expect(switchMeasure(line, "100", slice)).toEqual({ name: "Slice", count: "4" })
  const inexact = switchMeasure(line, "80", line.serving_sizes[1])
  expect(inexact).toMatchObject({ count: "" })
  expect(switchMeasure(line, inexact)).toBe("80")
  expect(switchMeasure(line, { name: "Slice", count: "2,5" })).toBe("62.5")
  expect(switchMeasure(line, "0", slice)).toMatchObject({ count: "0" })
  const adjusted = recalculate(toast, { amounts: { 1: { name: "Slice", count: "2,5" }, 2: "0" } })!
  expect(adjusted.body).toEqual({
    batch_version: "saved",
    ingredient_servings: { 1: { serving_name: "Slice", servings: 2.5 } },
    ingredient_grams: { 2: 0 },
  })
  expect(adjusted.quantities).toEqual({ 1: 62.5, 2: 0 })
  expect(adjusted.weight_grams).toBe(62.5)
  expect(portionNutrition(adjusted, 62.5).calories).toBe(75)
  expect(recalculate(toast, { amounts: { 1: "100" } })?.body?.ingredient_grams).toEqual({
    1: 100,
    2: 80,
  })
  expect(recalculate(toast, { amounts: { 1: { name: "Slice", count: "0" } } })?.weight_grams).toBe(
    80,
  )
  for (const count of ["", "-1", "0.001", "4000"]) {
    expect(recalculate(toast, { amounts: { 1: { name: "Slice", count } } })).toBeNull()
  }
  expect(recalculate(toast, { amounts: { 1: { name: "Spoon", count: "1" } } })).toBeNull()
})

it("includes extra ingredients only in this batch and preserves the original recipe version", () => {
  const extra = {
    item_id: 3,
    name: "Bread",
    grams: 50,
    per_100g: label,
    extra: true,
    pendingVersion: "label-v1",
    serving_sizes: [{ name: "Slice", grams: 25 }],
    measure: { serving_name: "Slice", serving_grams: 25, servings: 2 },
  }
  const adjusted = recalculate(batch, { amounts: {}, extras: [extra] })!
  expect(adjusted.body).toEqual({
    batch_version: "saved",
    ingredient_grams: { 1: 200, 2: 80 },
    extra_ingredients: { 3: "label-v1" },
    ingredient_servings: { 3: { serving_name: "Slice", servings: 2 } },
  })
  expect(adjusted.weight_grams).toBe(330)
  expect(adjusted.total.calories).toBe(500)
  expect(batch.ingredients).toHaveLength(2)
  expect(recalculate(batch, { amounts: {}, extras: [] })?.body).toBeUndefined()
  const cooked = recalculate(
    { ...batch, cooked_weight_grams: 250 },
    { amounts: { 3: "60" }, extras: [extra] },
  )!
  expect(cooked.weight_grams).toBe(250)
  expect(cooked.body?.ingredient_grams?.[3]).toBe(60)
})

it("preserves a selected share when an extra liquid has no known weight", () => {
  const draft = {
    date: "2026-12-30",
    meal: "lunch",
    unit: "grams" as const,
    quantity: "140",
    quarters: 2,
  }
  const juice = {
    item_id: 3,
    name: "Juice",
    millilitres: 100,
    per_100ml: label,
    grams_per_ml: null,
    extra: true,
    pendingVersion: "juice-v1",
  }
  const adjusted = recalculate(batch, { amounts: {}, extras: [juice] })!
  expect(adjusted.weight_grams).toBeNull()
  expect(adjusted.body?.ingredient_millilitres).toEqual({ 3: 100 })
  expect(adjustedPortion(draft, adjusted.weight_grams)).toMatchObject({
    unit: "batch_fraction",
    quantity: "0.5",
  })
  expect(adjustedPortion({ ...draft, quarters: undefined }, null).quantity).toBe("")
  expect(adjustedPortion(draft, 330).quantity).toBe("165")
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
  const preview = recalculate(mixed, { amounts: { 3: "100" } })!
  expect(preview.weight_grams).toBeNull()
  expect(preview.body).toEqual({
    batch_version: "saved",
    ingredient_grams: { 1: 200 },
    ingredient_millilitres: { 3: 100 },
  })
  expect(portionNutrition(preview, 100).calories).toBeNull()
  expect(portionNutrition(preview, 0.25, true).calories).toBe(90)
  expect(recalculate(mixed, { amounts: { 3: "0" } })?.weight_grams).toBe(200)
  const converted = { ...mixed, ingredients: [{ ...juice, grams_per_ml: 1.2 }] }
  expect(batchWeight(converted)).toBe(180)
  expect(loggedAmounts(1, converted)).not.toHaveProperty("ingredient_grams")
})
