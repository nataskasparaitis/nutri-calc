import { test, expect } from "@playwright/test"
import { isolated, login, register, logout, bread } from "./helpers"

// Exercise the same Rails file handler used by the production container, without Vite.
const origin = "http://127.0.0.1:3101"
test("release assets, deep links, barcode fallback, logging and sign-out", async ({
  page,
  request,
}) => {
  await isolated(page)
  const health = await request.get(origin + "/up")
  expect(health.ok()).toBe(true)
  const missing = await request.get(origin + "/api/v1/missing", {
    headers: { Accept: "application/json" },
  })
  expect(missing.status()).toBe(404)
  expect(missing.headers()["content-type"]).not.toContain("text/html")
  const asset = await request.get(origin + "/assets/index-missing0.js")
  expect(asset.status()).toBe(404)
  const direct = await page.goto(origin + "/foods?page=1")
  expect(direct?.headers()["cache-control"]).toContain("no-cache")
  expect(direct?.headers()["content-security-policy"]).toContain("frame-ancestors 'none'")
  const script = await page.locator("script[src]").first().getAttribute("src")
  const bundle = await request.get(origin + script, { headers: { "Accept-Encoding": "gzip" } })
  expect(bundle.headers()["cache-control"]).toContain("immutable")
  expect(bundle.headers()["content-encoding"]).toBe("gzip")
  const account = await register(page)
  await logout(page)
  await page.goto(origin + "/foods?page=1")
  await login(page, account)
  await page.reload()
  await page.getByRole("button", { name: "Scan or look up barcode", exact: true }).click()
  await page.getByLabel("Product barcode").fill("4006381333931")
  await page.getByText("Find in catalog").click()
  await expect(page.getByText("Check Open Food Facts")).toBeVisible()
  await page.getByText("Back to search").click()
  await bread(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await page.getByLabel("Measure", { exact: true }).selectOption("servings")
  await page.getByRole("button", { name: "Save to diary", exact: true }).click()
  await expect(page.getByText(/logged · 1 × Slice · 40 g/)).toBeVisible()
  const session = await page.request.get(origin + "/api/v1/session")
  expect(session.headers()["cache-control"]).toContain("no-store")
  await logout(page)
  await expect(page.getByLabel("Email")).toBeVisible()
})
test("stale asset prompt preserves drafts until the user chooses to reload", async ({ page }) => {
  await isolated(page)
  await page.goto(origin + "/foods")
  await register(page)
  const search = page.getByLabel("Search foods")
  await search.fill("Bread")
  await page.evaluate(() => window.dispatchEvent(new Event("vite:preloadError")))
  await expect(page.getByText("Reload site")).toBeVisible()
  await expect(search).toHaveValue("Bread")
  await page.getByText("Reload site").click()
  await expect(page.getByText("Reload site")).toHaveCount(0)
  await expect(search).toBeVisible()
})
