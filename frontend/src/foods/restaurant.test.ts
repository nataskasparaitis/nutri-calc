import { it, expect } from "vitest"
import { foodFilters, foodParams } from "./filters"
import { foodAmount } from "../diary/portion"
import { attributes } from "./attributes"
import { menuQuality, foodNutrition, type Food } from "./food"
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

it("keeps weighed menu labels in grams from the editor to the diary", () => {
  const form = new FormData()
  form.set("name", "Wrap")
  form.set("restaurant", "Cafe")
  form.set("category", "restaurants")
  form.set("label_unit", "g")
  form.set("calories_per_100g", "218")
  const food = { ...attributes(form).fields, menu_basis: "grams" } as unknown as Food
  expect(foodAmount(food).unit).toBe("grams")
  expect(foodSummary(food)).toBe("218 kcal per 100 g")
  expect(foodNutrition(food, 150)).toMatchObject({ calories: 327, salt: null })
})

it("calls out missing nutrients without treating zero as missing", () => {
  const food = {
    restaurant: "Cafe",
    menu_estimate: true,
    calories_per_portion: 120,
    protein_per_portion: 0,
    carbohydrate_per_portion: 30,
    fat_per_portion: 0,
  } as Food
  expect(menuQuality(food)).toBe("Estimated nutrition · Missing Salt")
  expect(menuQuality({ ...food, menu_estimate: false, salt_per_portion: 0 })).toBe("")
  expect(menuQuality({ restaurant: "Cafe" } as Food)).toBe("")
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
