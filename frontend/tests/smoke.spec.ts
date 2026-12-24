import { test, expect } from "@playwright/test"
test("opens without personal data", async ({ page }) => {
  await page.route("**/api/v1/**", (route) =>
    route.fulfill({ status: 401, json: { message: "Unauthorized" } }),
  )
  await page.goto("/")
  await expect(page.getByLabel("Email")).toBeVisible()
})
