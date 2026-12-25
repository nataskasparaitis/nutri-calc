import { test, expect, type Page } from "@playwright/test"
import { isolated, register } from "./helpers"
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
const food = { id: 1, name: "TOSTE Varškė", package_weight_grams: 500 }
const offers = listings.map((listing, i) => ({
  listing,
  store: stores[listing.store_id - 1],
  item_id: 1,
  quote: {
    packs: 1,
    total_cents: i ? 179 : 111,
    checked_at: price.checked_at,
    conditions: i ? { loyalty: "rimi" } : {},
    promotion: !i,
    savings_cents: i ? 0 : 68,
  },
  eur_per: i ? {} : { kg: 2.22 },
}))
async function setup(page: Page) {
  await isolated(page)
  const mock = (url: string, json: object) =>
    page.route("**/api/v1/" + url, (r) => r.fulfill({ json }))
  await mock("stores", { stores })
  await mock("items/1", { item: food })
  await mock("items/1/offers*", { offers, missing_store_ids: [2, 3, 4] })
  await mock("store_items?*", {
    listings: [
      { ...listings[0], id: 2, store_id: 2 },
      { ...listings[0], id: 3, store_id: 3 },
    ],
    pagination: { total_pages: 1 },
  })
  await mock("store_items/2/prices*", { prices: [{ ...price, available: false }] })
  await mock("store_items/3/prices*", {
    prices: [{ ...price, checked_at: "2020-01-01T00:00:00Z" }],
  })
}
test("product prices distinguish conditional, missing and stale prices from eligible packs", async ({
  page,
}) => {
  await setup(page)
  await page.goto("/foods/1")
  await register(page)
  await page.getByText("Prices", { exact: true }).click()
  for (const text of [
    "€1.11 per pack",
    "€2.22 / kg",
    "Unit price unknown",
    "No listing tracked",
    "Card: rimi",
    "Stale price",
    "Unavailable",
    "€1.79 per pack",
  ]) {
    await expect(page.getByText(text).first()).toBeVisible()
  }
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true)
})
