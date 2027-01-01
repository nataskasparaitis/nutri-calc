import { expect, it } from "vitest"
import { estimate, type MeasuredBatch } from "./MenuEstimate"
const label = { calories: 75, protein: 1, carbohydrate: 10, fat: 0, salt: 0 }
const batch: MeasuredBatch = {
  portions: "2",
  lines: [
    {
      item_id: 1,
      name: "Berries",
      per_100g: label,
      grams: 200,
      pendingVersion: "v1",
      serving_sizes: [{ name: "cup", grams: 100 }],
    },
    {
      item_id: 2,
      name: "Milk",
      per_100ml: { ...label, calories: 60, salt: null, fat: 3 },
      millilitres: 150,
      grams_per_ml: null,
      pendingVersion: "v2",
    },
  ],
  amounts: {},
}
it("scales a measured batch once, preserving missing fields, label versions and volume", () => {
  const meal = estimate(batch, 0.5)
  expect(meal?.values).toMatchObject({ calories: 60, fat: 1.13, salt: null })
  expect(meal?.components).toEqual([
    { item_id: 1, ingredient_version: "v1", grams: 200 },
    { item_id: 2, ingredient_version: "v2", millilitres: 150 },
  ])
  expect(
    estimate({ ...batch, amounts: { 1: { name: "cup", count: "1,5" } } }, 1)?.values.calories,
  ).toBe(101.25)
})
it("requires a yield, versioned labels and nonzero measured amounts", () => {
  const cases: Partial<MeasuredBatch>[] = [
    { portions: "0" },
    { portions: "1.222" },
    { lines: [] },
    { amounts: { 1: "0" } },
    { amounts: { 2: "" } },
  ]
  for (const invalid of cases) expect(estimate({ ...batch, ...invalid }, 1)).toBeNull()
  expect(
    estimate(
      { ...batch, lines: batch.lines.map((line) => ({ ...line, pendingVersion: undefined })) },
      1,
    ),
  ).toBeNull()
})
