import { expect, it } from "vitest"
import { render, screen } from "@testing-library/react"
import { shift, isDay } from "./date"
import { keys, type Daily } from "./model"
import { NutritionSummary } from "./NutritionSummary"
it("keeps local dates across Lithuanian daylight saving boundaries", () => {
  expect(shift("2026-03-29", 1)).toBe("2026-03-30")
  expect(shift("2026-10-25", -1)).toBe("2026-10-24")
  expect(isDay("2026-02-29")).toBe(false)
})
it("distinguishes partial totals, no target and zero targets", () => {
  const nutrition = Object.fromEntries(
    keys.map((k) => [k, { consumed: 1, remaining: null, goal: null }]),
  ) as Daily["nutrition"]
  nutrition.calories = { consumed: 5, remaining: -5, goal: 0 }
  nutrition.fiber.goal = 8
  render(
    <NutritionSummary
      data={{
        date: "2026-05-01",
        nutrition,
        missing_counts: { fiber: 1 } as Daily["missing_counts"],
        unknown_entries: 1,
      }}
    />,
  )
  expect(screen.getByText("Over goal")).toBeVisible()
  expect(screen.getByText("Over goal").parentElement).toHaveTextContent("5 kcal")
  expect(screen.getByText("0 kcal")).toBeVisible()
  expect(screen.getByText("Unknown")).toBeVisible()
  expect(screen.queryByText("No goal")).not.toBeInTheDocument()
})
