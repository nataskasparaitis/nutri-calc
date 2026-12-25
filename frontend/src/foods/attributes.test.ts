import { it, expect } from "vitest"
import { attributes } from "./attributes"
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

it("removes both serving fields and rejects photos the gallery cannot use", () => {
  const form = new FormData()
  form.set("image_url", "http://example.org/food.png")
  form.set("remove_serving", "on")
  expect(attributes(form).errors.image_url).toBeTruthy()
  expect(attributes(form).fields).toMatchObject({ serving_name: null, serving_grams: null })
})
