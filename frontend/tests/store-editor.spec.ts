import { test, expect } from "@playwright/test"
import { isolated, login } from "./helpers"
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
const listings = [1, 5].map((n) => ({
  id: n,
  item_id: 1,
  store_id: n,
  original_name: "Ruginė duona, 500 g",
  external_id: "BR" + n,
  package_weight_grams: 500,
  source_url: "https://example.test/bread",
}))
const price = {
  id: 1,
  price_cents: 179,
  discount_price_cents: 111,
  available: true,
  checked_at: "2026-03-16T08:30:00Z",
}
test("edit one store price and keep serving separate from net weight", async ({ page }, info) => {
  await isolated(page)
  await page.goto("/foods/new")
  await login(page)
  await page.getByLabel("Food name").fill("Test bread " + info.project.name)
  await page.getByLabel("Serving name").fill("slice")
  await page.getByLabel("Serving weight").fill("25")
  await page.getByLabel("Net weight").fill("500,00")
  await page.getByLabel("Energy (kcal)").fill("224")
  await page.getByText("Save food").click()
  await page.getByText("Edit food").click()
  await expect(page.getByLabel("Net weight")).toHaveValue("500")
  await expect(page.getByLabel("Serving weight")).toHaveValue("25")
  await page.getByText("Save food").click()
  await page.route("**/api/v1/stores", (r) => r.fulfill({ json: { stores } }))
  await page.route("**/api/v1/store_items?*", (r) =>
    r.fulfill({ json: { listings, pagination: { total_pages: 1 } } }),
  )
  const writes: unknown[] = []
  await page.route("**/store_items/*/prices*", (r) => {
    if (r.request().method() === "POST")
      writes.push([new URL(r.request().url()).pathname, r.request().postDataJSON()])
    return r.fulfill({ json: { prices: [price] } })
  })
  await page.getByText("Store prices").click()
  await page.getByRole("combobox", { name: "Store listing" }).selectOption("5")
  await expect(page.getByText(/Per pack · €1.11/)).toBeVisible()
  const sale = page.getByLabel("Discount price")
  await sale.fill("2,01")
  await expect(page.getByText("Confirm available & save")).toBeDisabled()
  await sale.fill("")
  await expect(page.getByText(/Per pack · €1.79/)).toBeVisible()
  await page.getByText("Confirm available & save").click()
  await expect(page.getByRole("dialog")).toHaveCount(0)
  expect(writes).toEqual([
    [
      "/api/v1/store_items/5/prices",
      {
        available: true,
        price_cents: 179,
        discount_price_cents: null,
        advertised_price_cents: null,
      },
    ],
  ])
})
