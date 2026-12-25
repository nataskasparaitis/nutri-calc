import { it, expect } from "vitest"
import { valid, last } from "./range"
it("counts inclusive calendar days across leap days and clock changes", () => {
  expect(last(7, "2024-03-04").from).toBe("2024-02-27")
  expect(valid(last(1, "2024-02-29"))).toBe(true)
  expect(valid(last(366, "2024-12-31"))).toBe(true)
  expect(valid(last(367, "2024-12-31"))).toBe(false)
  expect(valid({ from: "2025-02-29", to: "2025-03-30" })).toBe(false)
  expect(valid({ from: "2024-03-31", to: "2024-03-30" })).toBe(false)
})
