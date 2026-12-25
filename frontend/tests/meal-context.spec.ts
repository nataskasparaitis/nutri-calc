import { test, expect } from "@playwright/test"
import { isolated, register, bread } from "./helpers"
test("store settings and recipe creation preserve a past breakfast", async ({ page }) => {
  await isolated(page)
  const url = "/foods?date=2025-03-30&meal=breakfast"
  await page.goto(url)
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  const save = async (name: string) => {
    await expect(page.getByLabel("Date", { exact: true })).toHaveValue("2025-03-30")
    await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("breakfast")
    await btn(name).click()
    await expect(page).toHaveURL(/\/\?date=2025-03-30$/)
  }
  await page.getByText("Stores & offers").click()
  await page.getByText("Back to foods").click()
  await bread(page)
  await save("Log food")
  await page.goto(url)
  await page.getByText("Log a recipe").click()
  await btn("New recipe").click()
  await page.getByLabel("Recipe name").fill("Morning toast")
  await btn("Create recipe").click()
  await btn("Add ingredient").click()
  await bread(page)
  await page.getByLabel("Ingredient weight (g)").fill("100")
  await btn("Save ingredient").click()
  await page.getByRole("link", { name: "Log portion" }).click()
  await save("Log recipe")
  const breakfast = page.locator(".meal").filter({ hasText: "Breakfast" })
  await expect(breakfast.locator("a.log")).toHaveCount(2)
})
