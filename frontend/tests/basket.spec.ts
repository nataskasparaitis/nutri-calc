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
const chicken = {
  name: "Chicken breast",
  packs: 2,
  listing_id: 1,
  pack: { package_weight_grams: 500 },
  eur_per: { kg: 6 },
  total_cents: 600,
  conditions: {},
  promotion: false,
}
const loaf = {
  name: "Ruginė duona",
  packs: 1,
  listing_id: 2,
  pack: { package_weight_grams: 500 },
  eur_per: { kg: 2 },
  total_cents: 100,
  conditions: { loyalty: "rimi" },
  promotion: true,
}
const basket = {
  lines: [
    { id: 1, name: "Chicken", quantity: "600", unit: "grams" },
    { id: 2, name: "Loaf", quantity: "1", unit: "packs" },
  ],
  ranked: [{ store: stores[0], total_cents: 700, purchases: [chicken, loaf], missing_ids: [] }],
  incomplete: [
    {
      store: stores[4],
      total_cents: null,
      purchases: [{ ...loaf, total_cents: 70 }],
      missing_ids: [1],
    },
  ],
}
async function setup(page: Page) {
  await isolated(page)
  const mock = (url: string, json: object) =>
    page.route("**/api/v1/" + url, (r) => r.fulfill({ json }))
  await mock("stores", { stores })
  await mock("grocery_lists/1", { list: { id: 1, name: "Weekend shopping", user_id: 1 } })
  await mock("grocery_lists/1/grocery_items?*", {
    items: basket.lines.map((l) => ({ ...l, purchased: false, linked_name: l.name })),
    remaining: basket.lines.length,
    checkout: { count: 0, revision: "no-checked-items" },
    pagination: { total_pages: 1, total_entries: basket.lines.length, current_page: 1 },
  })
  await mock("grocery_lists/1/trips?*", { trips: [], pagination: { total_pages: 0 } })
  await mock("grocery_lists/1/basket?*", basket)
  await page.goto("/groceries/1")
  await register(page)
  await page.getByText("Compare basket").click()
}
test("basket ranks only complete stores and shows whole packs and gaps", async ({ page }) => {
  await setup(page)
  await expect(page.getByRole("dialog", { name: "Compare basket" })).toBeVisible()
  await expect(page.getByText("Full coverage · 1 of 2 stores")).toBeVisible()
  await page.getByText(/€7.00 · Lowest complete/).click()
  await expect(page.getByText(/2 × Chicken breast/)).toBeVisible()
  await expect(page.getByText(/600 grams/).first()).toBeVisible()
  await page.getByText(/Vilnius · Incomplete/).click()
  await expect(page.getByText("Partial subtotal · €0.70")).toBeVisible()
  await expect(page.getByText(/Missing · Chicken/)).toBeVisible()
  await page.getByText("Back to checklist").click()
  await expect(page.getByRole("button", { name: "Compare basket" })).toBeFocused()
  await expect(page.getByRole("checkbox", { name: "Chicken" })).not.toBeChecked()
})

test("split plan shows stop savings without checking anything off", async ({ page }) => {
  await setup(page)
  await page.route("**/basket?*split=true*", (r) =>
    r.fulfill({
      json: {
        ...basket,
        split: {
          total_cents: 670,
          savings_cents: 30,
          stores: { 1: [chicken], 5: [{ ...loaf, total_cents: 70 }] },
        },
      },
    }),
  )
  await page.getByText("Compare split plan").click()
  await expect(page.getByText("Shopping plan · €6.70")).toBeVisible()
  await expect(page.getByText(/2 stops · Save €0.30/)).toBeVisible()
  await page.getByText("Single store only").click()
  await expect(page.getByText("Shopping plan · €6.70")).toHaveCount(0)
  await page.keyboard.press("Escape")
  await expect(page.getByRole("checkbox", { name: "Chicken" })).not.toBeChecked()
})

test("idle list revisions keep the basket cached until a shared update", async ({ page }) => {
  let calls = 0
  page.on("request", (r) => {
    if (r.url().includes("/basket?")) calls++
  })
  await page.clock.install()
  await setup(page)
  await expect(page.getByText(/€7.00 · Lowest complete/)).toBeVisible()
  const poll = page.waitForResponse("**/api/v1/grocery_lists/1")
  await page.clock.fastForward(12000)
  await poll
  expect(calls).toBe(1)
  await page.route("**/api/v1/grocery_lists/1", (r) =>
    r.fulfill({
      json: { list: { id: 1, name: "Weekend shopping", user_id: 1 }, revision: "changed" },
    }),
  )
  const update = page.waitForRequest("**/api/v1/grocery_lists/1/basket?*")
  await page.clock.fastForward(6000)
  await update
  expect(calls).toBe(2)
})
