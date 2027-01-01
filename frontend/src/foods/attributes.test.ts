import { it, expect } from "vitest"
import { attributes } from "./attributes"
it("keeps drink servings separate from package volume and accepts decimal commas", () => {
  const form = new FormData()
  form.set("name", "Juice")
  form.set("label_unit", "ml")
  form.set("package_volume_ml", "500")
  form.set("serving_name", "Shot")
  form.set("serving_millilitres", "0")
  expect(attributes(form).errors.serving_millilitres_0).toBeTruthy()
  form.set("serving_millilitres", "37,5")
  expect(attributes(form).fields).toMatchObject({
    serving_sizes: [{ name: "Shot", millilitres: 37.5 }],
    package_volume_ml: 500,
  })
})
it("keeps older weighed servings when the optional drink serving is left empty", () => {
  const form = new FormData()
  form.set("name", "Juice")
  form.set("label_unit", "ml")
  form.set("serving_name", "")
  form.set("serving_millilitres", "")
  expect(attributes(form).fields).not.toHaveProperty("serving_sizes")
  form.set("remove_serving", "1")
  expect(attributes(form).fields.serving_sizes).toEqual([])
})
it("checks serving pairs, ranges, leading zeroes and comma decimals", () => {
  const form = new FormData()
  form.set("name", "Bread")
  form.set("serving_name", "Slice")
  form.set("barcode", "01234565")
  form.set("protein_per_100g", "100,01")
  expect(Object.keys(attributes(form).errors)).toEqual(["serving_grams_0", "protein_per_100g"])
  form.set("serving_grams", "30,5")
  form.set("protein_per_100g", "8")
  expect(attributes(form).fields).toMatchObject({
    barcode: "01234565",
    serving_sizes: [{ name: "Slice", grams: 30.5 }],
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
  expect(attributes(form).fields).toMatchObject({ serving_sizes: [] })
})

it("validates all measures and trims names before comparing them", () => {
  const input = new FormData()
  input.set("name", "Tomatoes")
  input.append("serving_name", " Tomato  ")
  input.append("serving_grams", "120")
  input.append("serving_name", "tomato")
  input.append("serving_grams", "0")
  const { errors } = attributes(input)
  expect(Object.keys(errors)).toEqual(["serving_name_1", "serving_grams_1"])
  input.delete("serving_name")
  input.append("serving_name", " Tomato ")
  input.append("serving_name", "Slice")
  input.delete("serving_grams")
  input.append("serving_grams", "120")
  input.append("serving_grams", "20,5")
  expect(attributes(input).fields.serving_sizes).toEqual([
    { name: "Tomato", grams: 120 },
    { name: "Slice", grams: 20.5 },
  ])
})
