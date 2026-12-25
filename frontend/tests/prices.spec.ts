import { test, expect, type Page } from "@playwright/test"
import { isolated, register, logout } from "./helpers"
const stores = [
  ["Barbora", "Vilnius"],
  ["Lidl", "Vilnius"],
  ["Maxima", "Vilnius"],
  ["Rimi", "Kaunas"],
  ["Rimi", "Vilnius"],
].map(([retailer = "", area = ""], i) => {
  const deals = ["Maxima", "Lidl"].includes(retailer)
  return {
    id: i + 1,
    source: retailer.toLowerCase(),
    retailer,
    area,
    channel: deals ? "in_store" : "online",
    coverage: deals ? "promotions" : "catalog",
    imports_available: true,
  }
})
async function setup(page: Page) {
  await isolated(page)
  await page.route("**/api/v1/stores", (r) => r.fulfill({ json: { stores } }))
  await page.goto("/foods")
  await register(page)
  await page.getByText("Stores & offers", { exact: true }).click()
}
test("store choices distinguish channels, cover areas and reset between accounts", async ({
  page,
}) => {
  await setup(page)
  await expect(page.getByText("5 stores included")).toBeVisible()
  await page.getByRole("combobox", { name: "Area" }).selectOption("Vilnius")
  await expect(page.getByText("Barbora · online · Vilnius")).toBeVisible()
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true)
  await page.getByLabel("Shopping method").selectOption("in_store")
  await expect(page.getByText(/Barbora/)).toHaveCount(0)
  await expect(page.getByText(/Maxima · in store · Vilnius · Deals only/)).toBeVisible()
  await page.getByLabel(/Lidl · in store/).check()
  await expect(page.getByText("1 store included")).toBeVisible()
  const all = page.getByRole("button", { name: /All matching stores/ })
  await expect(all).toHaveAttribute("aria-pressed", "false")
  await all.click()
  await expect(all).toHaveAttribute("aria-pressed", "true")
  await expect(page.getByText("2 stores included")).toBeVisible()
  await page.getByLabel("Lidl Plus").check()
  await page.getByText("Back to foods").click()
  await page.getByText("Stores & offers", { exact: true }).click()
  await expect(page.getByLabel("Lidl Plus")).toBeChecked()
  await logout(page)
  await register(page)
  await page.goto("/prices")
  await expect(page.getByLabel("Lidl Plus")).not.toBeChecked()
  await expect(page.getByText("5 stores included")).toBeVisible()
})

test("saved choices follow only their account and never include temporary coupons", async ({
  page,
}) => {
  await setup(page)
  const card = page.getByLabel("Lidl Plus")
  const coupons = page.getByLabel("Coupon labels")
  await card.check()
  await page.reload()
  await expect(card).not.toBeChecked()
  await card.check()
  await coupons.fill("this week")
  const save = page.getByRole("button", { name: "Save choices", exact: true })
  const request = page.waitForRequest((r) => r.url().endsWith("/store_preferences"))
  await save.click()
  expect((await request).postDataJSON()).toEqual({
    area: "",
    channel: "",
    stores: [],
    cards: ["lidl_plus"],
  })
  await expect(save).toBeDisabled()
  await expect(page.getByText(/Choices saved to your account/)).toBeVisible()
  await page.reload()
  await expect(card).toBeChecked()
  await expect(coupons).toHaveValue("")
  await page.getByRole("button", { name: "Forget saved choices" }).click()
  await expect(save).toBeEnabled()
  await page.reload()
  await expect(card).not.toBeChecked()
  await card.check()
  await save.click()
  await expect(page.getByText(/Choices saved to your account/)).toBeVisible()
  await logout(page)
  await register(page)
  await page.goto("/prices")
  await expect(card).not.toBeChecked()
  await expect(page.getByText("Forget saved choices")).toHaveCount(0)
})

test("price lookup reuses the food picker and returns to stores", async ({ page }) => {
  await setup(page)
  await page.getByRole("button", { name: "Find a food to compare" }).click()
  await page.getByLabel("Search foods").fill("Ruginė duona 100%_")
  await page.getByRole("button", { name: /Ruginė/ }).click()
  await page.getByText("Back to stores").click()
  await expect(page.getByRole("heading", { name: "Stores & offers" })).toBeVisible()
})
