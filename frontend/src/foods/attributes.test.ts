import { it, expect } from "vitest"
import { attributes, canEdit } from "./attributes"
import type { Food } from "./food"
it("allows only the creator to maintain a product", () => {
  const food = { creator_id: 2 } as Food
  expect(canEdit(food, 1)).toBe(false)
  expect(canEdit(food, 2)).toBe(true)
})
it("checks serving pairs, ranges, leading zeroes and comma decimals", () => {
  const form = new FormData()
  form.set("name", "Bread")
  form.set("serving_name", "Slice")
  form.set("barcode", "01234565")
  form.set("protein_per_100g", "100,01")
  expect(Object.keys(attributes(form).errors)).toEqual(["serving_grams", "protein_per_100g"])
  form.set("serving_grams", "30,5")
  form.set("protein_per_100g", "8")
  expect(attributes(form).fields).toMatchObject({
    barcode: "01234565",
    serving_grams: 30.5,
    protein_per_100g: 8,
  })
  form.set("barcode", "")
  expect(attributes(form).fields.barcode).toBeNull()
})
