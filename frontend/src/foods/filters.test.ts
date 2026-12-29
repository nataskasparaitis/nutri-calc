import { expect, it } from "vitest"
import { foodFilters, foodParams } from "./filters"

it("keeps the meal, date and literal search characters when paging", () => {
  const params = new URLSearchParams("meal=lunch&date=2026-03-29")
  const filters = { page: 2, text: "Varškė + 3% & _" }
  const next = foodParams(params, filters)
  expect(foodFilters(next)).toEqual(filters)
  expect(next.get("meal")).toBe("lunch")
  expect(next.get("date")).toBe("2026-03-29")
  expect(foodParams(next, { text: "", page: 1 }).toString()).toBe(params.toString())
})

it.each(["", "0", "-1", "3.5", "2e3", "2cats", "99999999999999999"])(
  "opens page one for invalid page %s",
  (value) => {
    expect(foodFilters(new URLSearchParams({ page: value })).page).toBe(1)
  },
)

it.each(["favorites", "recent", "frequent"] as const)(
  "round trips a scoped %s search and ignores private views for guests",
  (view) => {
    const filters = { page: 3, text: "sultys 1.5l", view, category: "drinks" }
    const params = foodParams(new URLSearchParams(), filters)
    expect(foodFilters(params)).toEqual(filters)
    expect(foodFilters(params, false)).toEqual({ ...filters, view: undefined })
  },
)
