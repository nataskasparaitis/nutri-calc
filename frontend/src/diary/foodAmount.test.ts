import { expect, it } from "vitest"
import { foodNutrition, type Food } from "../foods/food"
import { foodAmount, portionShares, servingAmount, servingCount } from "./portion"

const pizza = {
  package_weight_grams: 370,
  serving_name: "Slice",
  serving_grams: 46.25,
  calories_per_100g: 240,
  salt_per_100g: 1.5,
  carbohydrate_per_100g: 0,
} as Food

it("starts at 100 label units and keeps the correct package shortcuts", () => {
  expect(foodAmount(pizza)).toEqual({ unit: "grams", quantity: "100", pack: 370 })
  const liquid = { package_volume_ml: 500 } as Food
  expect(foodAmount(liquid)).toEqual({ unit: "millilitres", quantity: "100", pack: 500 })
  const both = { ...liquid, package_weight_grams: 520 }
  expect(foodAmount({ ...both, calories_per_100ml: 0 }).pack).toBe(500)
  expect(foodAmount({ ...both, calories_per_100g: 0 }).pack).toBe(520)
})

it("does not assume a serving when a compatible pack is unavailable", () => {
  for (const weight of [undefined, 0, 100000, 20.123]) {
    expect(foodAmount({ ...pizza, package_weight_grams: weight })).toEqual({
      unit: "grams",
      quantity: "100",
      pack: null,
    })
  }
  expect(foodAmount({ package_count: 12 } as Food).quantity).toBe("100")
  expect(foodAmount({ package_volume_ml: 300, calories_per_100g: 60 } as Food).quantity).toBe("100")
  expect(foodAmount({ ...pizza, calories_per_100ml: 60 })).toEqual({
    unit: "millilitres",
    quantity: "100",
    pack: null,
  })
})

it("offers only serving counts that produce loggable weights", () => {
  expect(servingAmount(1.5, 40)).toBe(60)
  expect(servingAmount(0.5, 46.25)).toBeNull()
  expect(servingAmount(2, 50000)).toBeNull()
})
it("rounds each share from the original amount, without zero or duplicate presets", () => {
  expect(portionShares(370, "pack").map((s) => s.quantity)).toEqual([92.5, 185, 277.5, 370])
  expect(portionShares(13.13, "pack").map((s) => s.quantity)).toEqual([3.28, 6.57, 9.85, 13.13])
  expect(portionShares(0.03, "pack")).toEqual([])
  expect(portionShares(852.5, "batch").map((s) => s.quantity)).toEqual([
    213.13, 426.25, 639.38, 852.5,
  ])
})

it("scales the matching label immediately, preserving unknowns, zero and half-up rounding", () => {
  expect(foodNutrition(pizza, 370)).toEqual({
    calories: 888,
    salt: 5.55,
    carbohydrate: 0,
    protein: null,
    fat: null,
  })
  expect(foodNutrition(pizza, 185).salt).toBe(2.78)
  expect(foodNutrition({ calories_per_100ml: 52 } as Food, 250).calories).toBe(130)
  expect(foodNutrition({ protein_per_100g: 2.01 } as Food, 50).protein).toBe(1.01)
})

it("only converts to servings when the portion can round-trip", () => {
  expect(servingCount(120, 40)).toBe(3)
  expect(servingCount(46.25, 46.25)).toBe(1)
  expect(servingCount(100, 46.25)).toBeNull()
})
