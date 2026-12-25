import { test, expect, type Page } from "@playwright/test"
import { isolated, login, register } from "./helpers"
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
const url = "https://www.rimi.lt/e-parduotuve/lt/produktai/duona/c/SH-3"
const rows = [
  "TOSTE kvietinė duona",
  "Ruginė duona",
  "Sėklų duona",
  "Juoda duona",
  "Viso grūdo duona",
].map((name, i) => ({
  id: i + 1,
  state: "preview",
  url: url + "/" + i,
  proposal: {
    name,
    external_id: "BR" + i,
    package_weight_grams: 500,
    calories_per_100g: 220,
    protein_per_100g: 8,
    price: { price_cents: 179, discount_price_cents: 111 },
  },
  evidence: { matched_id: null, candidates: [], conflicts: [] },
}))
const job = {
  id: 1,
  state: "ready",
  url,
  complete: false,
  store_id: 5,
  counts: { preview: 5 },
  retryable: true,
}
const pagination = { current_page: 1, total_pages: 1, total_entries: 5, per_page: 20 }
async function mock(page: Page) {
  await isolated(page)
  await page.route("**/api/v1/stores", (r) => r.fulfill({ json: { stores } }))
  await page.route("**/api/v1/price_notifications?*", (r) =>
    r.fulfill({ json: { notifications: [], pagination } }),
  )
  await page.route("**/api/v1/retail_imports/1?*", (r) =>
    r.fulfill({ json: { import: job, rows, pagination } }),
  )
}
test("preview validates store links, resumes interrupted work and is reloadable", async ({
  page,
}) => {
  await mock(page)
  let interrupted = true
  await page.route("**/api/v1/retail/validate", (r) =>
    r.fulfill({ json: { supported: r.request().postDataJSON().store_id === 5 } }),
  )
  await page.route("**/api/v1/retail_imports", (r) => {
    expect(r.request().postDataJSON()).toEqual({ store_id: 5, url, max_products: 5 })
    return r.fulfill({ json: { import: job } })
  })
  await page.route("**/api/v1/retail_imports/1?*", (r) =>
    r.fulfill({
      json: { import: interrupted ? { ...job, state: "running" } : job, rows, pagination },
    }),
  )
  await page.route("**/api/v1/retail_imports/1/retry_failed", (r) => {
    interrupted = false
    return r.fulfill({ json: { import: job } })
  })
  await page.goto("/prices")
  await login(page)
  await page.getByText("Import products").click()
  await page.getByLabel("Import from").selectOption("1")
  await page.getByLabel("Store link").fill(url)
  await page.getByText("Start preview").click()
  await expect(page.getByText(/Use a supported link/)).toBeVisible()
  await page.getByLabel("Import from").selectOption("5")
  await page.getByLabel("Store link").fill(url)
  await page.getByText("Start preview").click()
  await page.getByText("Resume interrupted preview").click()
  await expect(page.getByText(/ready · 5 preview/)).toBeVisible()
  await page.reload()
  await expect(page.getByText("TOSTE kvietinė duona", { exact: true })).toBeVisible()
})
test("import routes reject a shopper before reading private data", async ({ page }) => {
  await isolated(page)
  let reads = 0
  page.on("request", (r) => {
    if (r.url().includes("/retail_imports")) reads++
  })
  await page.goto("/imports/1")
  await register(page)
  await expect(page.getByText("Page not found")).toBeVisible()
  expect(reads).toEqual(0)
})
