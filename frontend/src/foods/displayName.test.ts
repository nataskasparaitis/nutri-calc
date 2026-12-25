import { expect, test } from "vitest"
import { displayName, foodCount } from "./displayName"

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
test("groups counts and uses singular for one result", () => {
  expect([0, 1, 22786].map(foodCount)).toEqual(["0 foods", "1 food", "22,786 foods"])
})
