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

test("cheapest verified price accounts for ties, quantity and selection", async ({ page }) => {
  await setup(page)
  await page.route("**/items/1/offers*", (r) => {
    const packs = Number(new URL(r.request().url()).searchParams.get("packs") || 1)
    return r.fulfill({
      json: {
        offers: offers.map((o) => ({
          ...o,
          quote: { ...o.quote, packs, total_cents: packs === 2 ? 222 : o.quote.total_cents },
        })),
        missing_store_ids: [],
      },
    })
  })
  await page.goto("/prices/1")
  await register(page)
  await expect(page.getByText("Cheapest among checked offers")).toBeVisible()
  const input = page.getByLabel("Number of packs")
  await input.fill("0")
  await expect(page.getByRole("table")).toHaveCount(0)
  await input.fill("2")
  await expect(page.getByText("Joint lowest")).toHaveCount(2)
  const height = await input.evaluate((field) => field.getBoundingClientRect().height)
  await page.locator("summary").click()
  expect(await input.evaluate((field) => field.getBoundingClientRect().height)).toBe(height)
  await page.getByLabel(/Barbora · online/).check()
  await expect(page.getByText("Joint lowest")).toHaveCount(0)
  await expect(page.getByText(/€2.22 for 2 packs/)).toHaveCount(1)
})

async function alternatives(page: Page) {
  await setup(page)
  const group = { id: 1, name: "Wholegrain bread", unit: "kg" }
  const pagination = { current_page: 1, total_pages: 1, total_entries: 1 }
  await page.route("**/alternative_groups?*", (r) =>
    r.fulfill({ json: { groups: [group], pagination } }),
  )
  await page.route("**/alternative_groups/1/offers?*", (r) => {
    const args = new URL(r.request().url()).searchParams
    const result =
      args.get("brand") === "Missing"
        ? []
        : offers.map((o) => ({
            ...o,
            brand: "Farm",
            ...(args.get("rank") === "protein_cost"
              ? { protein_per_100g: 20, eur_per_100g_protein: 3, eur_per: { kg: 6 } }
              : { protein_per_100g: null }),
          }))
    return r.fulfill({ json: { offers: result, pagination } })
  })
  await page.goto("/prices/1")
  await register(page)
  await page.getByText("Compare alternatives").click()
  await page.getByRole("combobox", { name: "Comparable group" }).selectOption("1")
}
test("combined alternative filters accept commas, empty results and clearing", async ({ page }) => {
  await alternatives(page)
  await expect(page.getByText(/Protein unknown/).first()).toBeVisible()
  await page.getByLabel("Brand").fill("Missing")
  await page.getByLabel(/Maximum €/).fill("4,50")
  await page.getByLabel(/Minimum protein/).fill("9,5")
  await page.getByLabel("Discounts only").check()
  const request = page.waitForRequest(/alternative_groups\/1\/offers.*brand=Missing/)
  await page.getByText("Apply filters").click()
  expect(Object.fromEntries(new URL((await request).url()).searchParams)).toMatchObject({
    maximum_price: "4.50",
    minimum_protein: "9.5",
    discounts_only: "true",
  })
  await expect(page.getByText(/No matching packs/)).toBeVisible()
  await page.getByText("Clear filters").click()
  await expect(page.getByText(/Sorted by price/)).toBeVisible()
  await expect(page.getByText("Cheapest among checked offers")).toHaveCount(0)
})

test("history shows the previous low and gaps for one listing without changing quantity", async ({
  page,
}) => {
  await setup(page)
  const trend = {
    current: offers[0]!.quote,
    history: [111, 179, 179, 129, 129, 111, 179].map((total_cents, i) => ({
      total_cents,
      same_pack: true,
      date: "2026-03-" + (16 - i),
      price: { ...price, id: i + 1, loyalty: i === 3 ? "rimi" : null },
    })),
    sparse: false,
    previous_low_cents: 111,
    missing_dates: ["2026-03-09", "2026-03-08"],
  }
  await page.route("**/store_items/1/trend?*", (r) => r.fulfill({ json: trend }))
  await page.goto("/prices/1")
  await register(page)
  await page.getByText("Price history").first().click()
  const dialog = page.getByRole("dialog")
  await expect(dialog.getByText("Matches the previous low")).toBeVisible()
  await expect(dialog.getByRole("row")).toHaveCount(8)
  await dialog.getByText(/Days without observations/).click()
  await expect(dialog.getByText(/2026-03-09/)).toBeVisible()
  await page.keyboard.press("Escape")
  await expect(page.getByLabel("Number of packs")).toHaveValue("1")
})

test("protein cost retains the price per kg and works from the keyboard", async ({ page }) => {
  await alternatives(page)
  const sort = page.getByRole("combobox", { name: "Order by" })
  await sort.focus()
  await sort.press("End")
  await sort.press("Enter")
  await page.getByText("Apply filters").press("Enter")
  for (const amount of ["€3.00 / 100 g protein", "€6.00 / kg", "Farm · 20 g protein / 100 g"]) {
    await expect(page.getByText(amount, { exact: true }).first()).toBeVisible()
  }
  await expect(page.getByText(/unknown or zero protein/)).toBeVisible()
})

test("personal price watch validates price, saves, pauses, edits and deletes", async ({ page }) => {
  await setup(page)
  let watch: Record<string, unknown> | null = null
  await page.route("**/api/v1/price_watches**", (r) => {
    const req = r.request()
    if (req.method() === "GET")
      return r.fulfill({ json: { watches: watch ? [watch] : [], pagination: { total_pages: 1 } } })
    if (req.method() === "DELETE") {
      watch = null
      return r.fulfill({ status: 204 })
    }
    watch = { id: 1, target: food, ...watch, ...req.postDataJSON() }
    return r.fulfill({ json: { watch } })
  })
  await page.goto("/prices/1")
  await register(page)
  await page.getByText("Watch price").click()
  await page.getByLabel("Notify me about").selectOption("price")
  const target = page.getByLabel("Target (€)")
  await target.fill("0")
  await expect(page.getByText("Save watch")).toBeDisabled()
  await target.fill("5,00")
  await page.getByRole("combobox", { name: "Per", exact: true }).selectOption("kg")
  await page.getByText("Save watch").click()
  await expect(page.getByText("Watch saved")).toBeVisible()
  expect(watch).toMatchObject({ unit: "kg", target_cents: 500, item_id: 1 })
  await page.goto("/prices")
  await page.getByText("My price watches").click()
  await page.getByText("Pause", { exact: true }).click()
  await page.getByText("Resume").click()
  await page.getByText("Edit watch").click()
  await page.getByLabel("Notify me about").selectOption("sale")
  await page.getByText("Save watch").click()
  await expect(page.getByText(/New discount ·/)).toBeVisible()
  await page.getByText("Delete watch").click()
  await page.getByText("Confirm deletion").click()
  await expect(page.getByText(/No watches yet/)).toBeVisible()
})

test("private price inbox marks expired matches read and distinguishes unavailable stock", async ({
  page,
}) => {
  await setup(page)
  let read = false
  await page.route("**/price_notifications?*", (r) =>
    r.fulfill({
      json: {
        notifications: offers.map((o, i) => ({
          id: i + 1,
          status: "unavailable",
          read_at: !i && read ? "2026-03-16" : null,
          offer: {
            ...o,
            name: food.name,
            quote: {
              ...o.quote,
              checked_at: new Date().toISOString(),
              valid_until: i ? null : "2020-01-01",
            },
          },
        })),
        pagination: { total_pages: 1 },
      },
    }),
  )
  await page.route("**/price_notifications/1", (r) => {
    read = true
    return r.fulfill({ json: {} })
  })
  const quotes: string[] = []
  page.on("request", (r) => {
    if (r.url().includes("/quote?")) quotes.push(r.url())
  })
  await page.goto("/prices")
  await register(page)
  await page.getByText(/2 unread/).click()
  await expect(page.getByText(/· Expired/)).toBeVisible()
  await expect(page.getByText(/· Unavailable/)).toBeVisible()
  expect(quotes).toEqual([])
  await page.getByText("Mark as read").first().click()
  await expect(page.getByText(/1 unread/)).toBeVisible()
  await page.reload()
  await expect(page.getByText(/1 unread/)).toBeVisible()
  await page.getByText(/1 unread/).click()
  await page.getByText("Compare now").first().click()
  await expect(page.getByRole("link", { name: "Back to stores" })).toBeVisible()
  await expect(page.getByText("Cheapest among checked offers")).toBeVisible()
})
