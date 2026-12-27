import { it, expect } from "vitest"
import { portionLabel } from "./portionLabel"

it("uses the saved measure even when the amount also matches a batch fraction", () => {
  expect(
    portionLabel({
      grams: 90,
      batch_weight_grams: 180,
      measure: { servings: 1.5, serving_name: "Riekė" },
    }),
  ).toBe("1.5 × Riekė · 90 g")
})
it("matches only the saved batch shortcuts at log precision", () => {
  expect(portionLabel({ grams: 83.25, batch_weight_grams: 333 })).toBe("¼ batch · 83.25 g")
  expect(portionLabel({ grams: 166.51, batch_weight_grams: 333.01 })).toBe("½ batch · 166.51 g")
  expect(portionLabel({ grams: 75, batch_weight_grams: 100 })).toBe("¾ batch · 75 g")
  expect(portionLabel({ grams: 250, batch_weight_grams: 250 })).toBe("Whole batch · 250 g")
  expect(portionLabel({ grams: 166.5, batch_weight_grams: 333.01 })).toBe("166.5 g")
})
it("keeps historical quantities, volumes and estimates readable", () => {
  expect(portionLabel({ grams: 120, measure: { serving_name: "slice" } })).toBe("120 g")
  expect(portionLabel({ millilitres: 125, estimated: true })).toBe("125 ml · Estimated nutrition")
})
