import { it, expect } from "vitest"
import { positive, labelUnit } from "./food"
it("accepts local grams and refuses incomplete or ambiguous amounts", () => {
  expect(positive("12,75")).toBe(12.75)
  expect(positive("1.2")).toBe(1.2)
  for (const v of ["", "0", "0,0", "3e2", "-1", "12.", "0,122", "3.4,2", "100000"])
    expect(positive(v)).toBeNull()
})

it("uses millilitres for an unlabelled bottle and respects any known weight basis", () => {
  const bottle = { package_volume_ml: 500 }
  expect(labelUnit(bottle)).toBe("ml")
  expect(labelUnit({ ...bottle, calories_per_100g: 0 })).toBe("g")
  expect(labelUnit({ ...bottle, package_weight_grams: 400 })).toBe("g")
  expect(labelUnit({ ...bottle, calories_per_100ml: 43 })).toBe("ml")
})
