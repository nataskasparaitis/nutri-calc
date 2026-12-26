import { expect, test } from "vitest"
import { displayName, foodCount, foodSummary } from "./displayName"

test("only moves an equivalent trailing size to the pack line", () => {
  expect(displayName("Grūdėta varškė, 7 %, 200 g", { package_weight_grams: 200 })).toBe(
    "Grūdėta varškė, 7 %",
  )
  expect(displayName("Rice 0.5 KG", { package_weight_grams: 500 })).toBe("Rice")
  expect(displayName("Milk, 0,25l", { package_volume_ml: 250 })).toBe("Milk")
  expect(displayName("Eggs 10 vnt.", { package_count: 10 })).toBe("Eggs")
})
test.each([
  ["Anakardžių riešutai ARIMEX, 300g", 300, "Anakardžių riešutai ARIMEX"],
  ["TEX MĖX, 28 g", 28, "TEX MĖX"],
  ["Trail mix 100 g", 100, "Trail mix"],
])("keeps the final letter of %s and removes its repeated size", (name, grams, expected) => {
  expect(displayName(name, { package_weight_grams: grams })).toBe(expected)
})

test("shows each verified quantity once and keeps incomplete pairs", () => {
  const pack = { package_weight_grams: 67, package_volume_ml: 90 }
  const name = "PASAKA GELATO, 90 ml / 67 g"
  expect(displayName(name, pack)).toBe("PASAKA GELATO")
  expect(displayName(name, { package_weight_grams: 67 })).toBe(name)
  expect(displayName(name, { ...pack, package_volume_ml: 67 })).toBe(name)
  expect(displayName("PASAKA GELATO, 67 g", pack)).toBe("PASAKA GELATO")
  expect(displayName("Toffee, 200 g", { package_weight_grams: 200, package_volume_ml: 200 })).toBe(
    "Toffee",
  )
  expect(foodSummary({ ...pack, calories_per_100g: null })).toBe("67 g · 90 ml")
})

test("keeps both weights on the olive label when the pack line only has one", () => {
  const name = "Alyvuogės KALAMATA su kauliukais 300g/175g"
  expect(displayName(name, { package_weight_grams: 175 })).toBe(name)
})

test.each([
  "4 x 100 g",
  "4X 100 g",
  "Bars 4 x 100 g",
  "Bars 4 × 100 g",
  "Bars 4 * 100 g",
  "ARIMEX, 300 g",
  "4×100 g",
  "100 g",
  "Food 200 g",
  "Food 100 ml",
  "Food 50–100 g",
  "Food 100 g drained",
  "Food 100 g / 100 g",
])("keeps ambiguous or distinct sizes in %s", (name) => {
  expect(displayName(name, { package_weight_grams: 100 })).toBe(name)
})
test.each([
  [{ package_weight_grams: 1000, calories_per_100g: 350 }, "1 kg · 350 kcal per 100 g"],
  [
    { package_volume_ml: 1500, calories_per_100g: null, calories_per_100ml: 0 },
    "1.5 L · 0 kcal per 100 ml",
  ],
  [{ package_weight_grams: 1234.56, calories_per_100g: null }, "1.23456 kg"],
  [
    { package_weight_grams: 999.99, package_volume_ml: 2000, calories_per_100g: null },
    "999.99 g · 2 L",
  ],
  [{ package_count: 4, package_volume_ml: 1320, calories_per_100g: null }, "1.32 L · 4 pcs"],
  [{ package_weight_grams: 300, calories_per_100g: 603 }, "300 g · 603 kcal per 100 g"],
  [
    { package_volume_ml: 500, calories_per_100g: null, calories_per_100ml: 0 },
    "500 ml · 0 kcal per 100 ml",
  ],
  [{ package_weight_grams: 225, calories_per_100g: null }, "225 g"],
  [{ package_count: 6, calories_per_100g: null }, "6 pcs"],
  [{ package_volume_ml: 500, calories_per_100g: 0 }, "500 ml · 0 kcal per 100 g"],
  [{ calories_per_100g: 275 }, "275 kcal per 100 g"],
  [{ calories_per_100g: 0 }, "0 kcal per 100 g"],
  [{ calories_per_100g: null }, ""],
])("formats only available food card details for %j", (food, expected) => {
  expect(foodSummary(food)).toBe(expected)
})

test("keeps serving information with known energy and never substitutes it for package size", () => {
  const serving = { serving_name: "Slice", serving_grams: 40 }
  expect(foodSummary({ ...serving, calories_per_100g: 210 })).toBe(
    "210 kcal per 100 g · Slice (40 g)",
  )
  expect(foodSummary({ ...serving, calories_per_100g: null })).toBe("")
})

test("groups counts and uses singular for one result", () => {
  expect([0, 1, 22786].map(foodCount)).toEqual(["0 foods", "1 food", "22,786 foods"])
})
test("distinguishes estimated food cards from product labels", () => {
  expect(
    foodSummary({
      calories_per_100g: 46,
      nutrition_estimate: {
        name: "Apple",
        url: "https://www.matvaretabellen.no/en/apple-unspecified-raw/",
      },
    }),
  ).toBe("Estimated · 46 kcal per 100 g")
})
