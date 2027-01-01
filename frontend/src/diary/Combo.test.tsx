import { expect, it } from "vitest"
import { combination, emptyPart } from "./Combo"
import type { Food } from "../foods/food"
const options = [
  {
    id: 1,
    restaurant: "Cafe",
    calories_per_portion: 500,
    protein_per_portion: 20,
    salt_per_portion: 0,
  },
  { id: 2, restaurant: "Cafe", menu_basis: "grams", calories_per_100g: 200, protein_per_100g: 7 },
] as Food[]
it("sums selected parts before scaling the meal, keeping missing nutrients unknown", () => {
  const meal = combination(
    options,
    [
      { id: 1, amount: "1" },
      { id: 2, amount: "125,5" },
    ],
    0.5,
  )
  expect(meal?.values).toMatchObject({ calories: 375.5, protein: 14.39, salt: null })
  expect(meal?.components).toEqual([
    { item_id: 1, portions: 1 },
    { item_id: 2, grams: 125.5 },
  ])
  expect(combination(options, [emptyPart], 1)).toBeNull()
  expect(combination(options, [{ id: 2, amount: "" }], 1)).toBeNull()
})
it("scales a weighed share of a labelled portion without assuming a piece weight", () => {
  const part = { id: 1, amount: "20", weighed: true }
  expect(combination(options, [part], 1)).toBeNull()
  const meal = combination([{ ...options[0], package_weight_grams: 80 } as Food], [part], 1)
  expect(meal?.values).toMatchObject({ calories: 125, protein: 5, salt: 0 })
  expect(meal?.components).toEqual([{ item_id: 1, grams: 20 }])
})
