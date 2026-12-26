import { it, expect } from "vitest"
import { render, screen } from "@testing-library/react"
import { attributes } from "./attributes"
import { perHundred, type Food } from "./food"
import { LabelValues } from "./Preview"
it("round-trips an unknown bread label, an explicit zero and a cleared value", () => {
  const form = new FormData()
  form.set("name", "Duona")
  form.set("calories_per_100g", "218")
  form.set("salt_per_100g", "")
  form.set("carbohydrate_per_100g", "0")
  const { fields, errors } = attributes(form)
  expect(errors).toEqual({})
  expect(fields).toMatchObject({ salt_per_100g: null, carbohydrate_per_100g: 0 })
  const food = JSON.parse(JSON.stringify(fields)) as Food
  render(<LabelValues values={perHundred(food)} />)
  expect(screen.getByText("0 g")).toBeVisible()
  expect(screen.getByText("218 kcal")).toBeVisible()
  expect(screen.getAllByText("Unknown")).toHaveLength(3)
  form.set("calories_per_100g", "")
  expect(attributes(form).fields.calories_per_100g).toBeNull()
})
