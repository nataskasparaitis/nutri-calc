import { test, expect } from "@playwright/test"
import { isolated, login } from "./helpers"
test("missing nutrients label entries and leave gaps in the trend", async ({ page }) => {
  await isolated(page)
  await page.goto("/?date=2025-03-30")
  await login(page)
  await expect(page.getByText("Missing Fiber", { exact: true }).first()).toBeVisible()
  const toggle = page.getByRole("button", { name: "All nutrients" })
  if (await toggle.isVisible()) await toggle.click()
  await expect(page.getByRole("row", { name: /Protein/ })).toContainText("1250 g")
  await page.goto("/progress?from=2025-03-29&to=2025-03-30")
  await page.getByLabel("Nutrient", { exact: true }).selectOption("fiber")
  const partial = page.getByRole("button", { name: "30 Mar 2025, Unknown (partial)" })
  await expect(partial).toBeVisible()
  await expect(partial.locator("i")).toHaveCount(0)
  await expect(page.getByRole("button", { name: "29 Mar 2025, No entries" })).toBeVisible()
  await page.getByLabel("Nutrient", { exact: true }).selectOption("carbohydrate")
  await expect(page.getByRole("button", { name: "30 Mar 2025, 0 g" })).toBeVisible()
})
