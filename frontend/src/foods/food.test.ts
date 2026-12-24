import { it, expect } from "vitest"
import { positive } from "./food"
it("accepts local grams and refuses incomplete or ambiguous amounts", () => {
  expect(positive("12,75")).toBe(12.75)
  expect(positive("1.2")).toBe(1.2)
  for (const v of ["", "0", "0,0", "3e2", "-1", "12.", "0,122", "3.4,2", "100000"])
    expect(positive(v)).toBeNull()
})
