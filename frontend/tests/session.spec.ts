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
  await expect(page.getByRole("button", { name: "Create food" })).toBeVisible()
  await logout(page)
})

test("Today fits on one line beside the date controls on a narrow phone", async ({ page }) => {
  await isolated(page)
  await page.setViewportSize({ width: 320, height: 680 })
  await page.goto("/?date=2026-03-16")
  await login(page)
  await page.getByLabel("Previous day").click()
  await expect(page.getByLabel("Diary date")).toHaveValue("2026-03-15")
  await page.evaluate(() => document.fonts.ready)
  const today = page.getByRole("button", { name: "Today", exact: true })
  const layout = await today.evaluate((button) => {
    const range = document.createRange()
    range.selectNodeContents(button)
    const rect = button.getBoundingClientRect()
    const text = range.getBoundingClientRect()
    return {
      lines: range.getClientRects().length,
      fits:
        text.left >= rect.left &&
        text.right <= rect.right &&
        document.documentElement.scrollWidth <= innerWidth,
    }
  })
  expect(layout).toEqual({ lines: 1, fits: true })
  await page.getByLabel("Next day").click()
  await expect(page.getByLabel("Diary date")).toHaveValue("2026-03-16")
  await today.click()
  await expect(today).toHaveCount(0)
})
