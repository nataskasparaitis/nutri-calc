import { expect, it } from "vitest"
import { render, screen } from "@testing-library/react"
import { MemoryRouter } from "react-router-dom"
import { Account } from "../auth/session"
import { RecipeNutrition } from "./RecipeNutrition"

const unknown = { calories: null, fat: null, carbohydrate: null, protein: null, salt: null }
const per_100ml = { calories: 25, fat: 0, carbohydrate: 5, protein: 1, salt: null }

function warning(admin: boolean, saved: boolean, pack: { package_weight_grams?: number }) {
  const line = {
    item_id: 7,
    name: "Pepper sauce",
    grams: 10,
    per_100g: unknown,
    volume_label: { per_100ml, ...pack },
  }
  return (
    <MemoryRouter>
      <Account.Provider value={{ id: 1, nickname: "Cook", email: "cook@example.test", admin }}>
        <RecipeNutrition
          values={unknown}
          batch={{ version: "a", cooked_weight_grams: null, ingredients: [line] }}
          saved={saved}
        />
      </Account.Provider>
    </MemoryRouter>
  )
}

it("only offers catalog edits to an admin on a live recipe and identifies actual label gaps", () => {
  const pack = { package_weight_grams: 100 }
  const { rerender } = render(warning(true, false, pack))
  expect(screen.getByText(/volume of the 100 g pack/)).toBeVisible()
  expect(screen.getByText("Missing values · Salt")).toBeVisible()
  expect(screen.getByRole("link", { name: "Edit food" })).toHaveAttribute("href", "/foods/7/edit")
  rerender(warning(true, true, pack))
  expect(screen.queryByRole("link")).toBeNull()
  rerender(warning(false, false, {}))
  expect(screen.queryByRole("link")).toBeNull()
  expect(screen.getByText(/weight and volume of the same pack/)).toBeVisible()
})
