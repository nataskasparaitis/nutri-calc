import { it, expect } from "vitest"
import { foodFilters, foodParams } from "./filters"
import { attributes } from "./attributes"
import { foodNutrition, type Food } from "./food"
import { foodSummary } from "./displayName"

it("keeps a restaurant through search and pagination and clears it outside Restaurants", () => {
  const params = new URLSearchParams(
    "category=restaurants&restaurant=Corner+Cafe&page=2&search=pie",
  )
  const filters = foodFilters(params)
  expect(filters.restaurant).toBe("Corner Cafe")
  expect(foodParams(params, { ...filters, page: 3 }).get("restaurant")).toBe("Corner Cafe")
  expect(foodParams(params, { ...filters, category: "dairy" }).has("restaurant")).toBe(false)
  expect(
    foodFilters(new URLSearchParams("category=bakery&restaurant=Other")).restaurant,
  ).toBeUndefined()
})

it("accepts a large meal and retains missing nutrients when scaling small portions", () => {
  const form = new FormData()
  form.set("name", "Family box")
  form.set("category", "restaurants")
  form.set("calories_per_portion", "1570")
  form.set("salt_per_portion", "1,45")
  expect(attributes(form).errors.restaurant).toBeTruthy()
  form.set("restaurant", " Corner Cafe ")
  const { fields, errors } = attributes(form)
  expect(errors).toEqual({})
  expect(fields).not.toHaveProperty("calories_per_100g")
  expect(fields.restaurant).toBe("Corner Cafe")
  const food = fields as unknown as Food
  expect(foodSummary(food)).toBe("1570 kcal per portion")
  expect(foodSummary({ ...food, menu_estimate: true })).toBe("Estimated · 1570 kcal per portion")
  expect(foodNutrition(food, 0.5)).toMatchObject({ calories: 785, salt: 0.73, protein: null })
})
