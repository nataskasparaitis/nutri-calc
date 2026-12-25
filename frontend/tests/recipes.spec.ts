import { test, expect } from "@playwright/test"
import { isolated, register, logout } from "./helpers"
test("recipe library keeps copies private, saves favorites and retires only the chosen recipe", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  const title = (name: string) => page.getByRole("heading", { name, exact: true })
  const name = page.getByLabel("Recipe name")
  await btn("New recipe").click()
  await name.fill("Soup")
  await btn("Create recipe").click()
  await expect(title("Soup")).toBeVisible()
  const original = page.url()
  await btn("Favorite").click()
  await expect(btn("Remove favorite")).toBeEnabled()
  await btn("Duplicate").click()
  await name.fill("Soup")
  await expect(btn("Create copy")).toBeDisabled()
  await name.fill("Broth")
  await btn("Create copy").click()
  await expect(title("Broth")).toBeVisible()
  await btn("Edit recipe").click()
  await name.fill("Soup")
  await btn("Save recipe").click()
  await expect(page.getByRole("alert")).toBeVisible()
  await name.fill("Stock")
  await btn("Save recipe").click()
  await expect(title("Stock")).toBeVisible()
  await btn("Retire").click()
  await btn("Retire recipe").click()
  await btn("Favorites").click()
  await page.getByRole("link", { name: "Soup", exact: true }).click()
  await btn("Remove favorite").click()
  await expect(btn("Favorite")).toBeEnabled()
  await page.getByText("Back to recipes").click()
  await expect(title("No favorite recipes yet")).toBeVisible()
  await logout(page)
  await page.goto(original)
  await register(page)
  await expect(title("Recipe unavailable")).toBeVisible()
  await expect(btn("Edit recipe")).toHaveCount(0)
})

test("recipe library opens a saved recipe from someone else read only", async ({ page }) => {
  await isolated(page)
  const recipe = { id: 100000, name: "Porridge", user_id: 999999 }
  await page.route("**/favorite_recipes?*", (route) =>
    route.fulfill({
      json: {
        favorite_recipes: [{ id: 7, recipe }],
        pagination: { current_page: 1, total_pages: 1, total_entries: 1, per_page: 20 },
      },
    }),
  )
  await page.route("**/public_recipes/100000", (route) =>
    route.fulfill({
      json: {
        recipe: {
          ...recipe,
          ingredients: [{ item_id: 1, name: "Oats", grams: 50 }],
          total: {},
          weight_grams: 50,
        },
      },
    }),
  )
  await page.route("**/favorite_recipes/membership?*", (route) =>
    route.fulfill({ json: { favorite_id: 7 } }),
  )
  await page.goto("/recipes?view=favorites&log=1&meal=lunch&date=2026-03-16")
  await register(page)
  await page.getByRole("link", { name: "Porridge" }).click()
  await expect(page.getByRole("button", { name: "Remove favorite" })).toBeVisible()
  await page.route("**/recipes/100000/duplicate", (route) =>
    route.fulfill({ json: { recipe: { id: 12345 } } }),
  )
  await page.getByText("Copy privately and log").click()
  await page.getByText("Continue to portion").click()
  await expect(page).toHaveURL(/\/recipes\/12345\?date=2026-03-16&meal=lunch&log=1$/)
  await expect(page.getByRole("button", { name: "Edit recipe" })).toHaveCount(0)
})

test("recipe description accepts multiline plain text and can be cleared", async ({ page }) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  await page.getByText("New recipe").click()
  await page.getByLabel("Recipe name").fill("Soup")
  const description = page.getByLabel("Description (optional)")
  const text = "Mix ingredients.\n<strong>Serve warm.</strong>"
  await description.fill(text)
  await page.getByText("Create recipe").click()
  const note = page.locator(".recipe-description")
  await expect(note).toHaveText(text)
  await page.reload()
  await expect(note).toHaveText(text)
  await expect(note.locator("strong")).toHaveCount(0)
  await page.getByText("Edit recipe").click()
  await description.clear()
  await page.getByText("Save recipe").click()
  await expect(page.getByRole("dialog")).toHaveCount(0)
  await expect(note).toHaveCount(0)
  await page.reload()
  await expect(page.getByText("Edit recipe")).toBeVisible()
  await expect(note).toHaveCount(0)
})
