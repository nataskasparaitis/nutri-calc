import { expect, test } from "@playwright/test"
import { isolated, login, logout, register } from "./helpers"

test("the browser can register, restore a session and sign in as an admin", async ({ page }) => {
  await isolated(page)
  await page.goto("/?date=2026-03-29")
  await register(page)
  await page.reload()
  await expect(page.getByText("Daily nutrition")).toBeVisible()
  await logout(page)
  await login(page)
  await page.getByRole("link", { name: "Foods" }).click()
  await expect(page.getByText("Create food")).toBeVisible()
  await logout(page)
})
