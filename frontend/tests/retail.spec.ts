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
    if (r.request().method() === "GET")
      return r.fulfill({ json: { imports: [{ ...job, created_at: "2026-03-16T08:30:00Z" }] } })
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
  await expect(page.getByRole("link", { name: /#1/ })).toHaveAttribute("href", "/imports/1")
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

test("review selections persist across import pages and failed rows can be retried", async ({
  page,
}) => {
  await mock(page)
  await page.route("**/retail_imports/1?*", (r) => {
    const current = Number(new URL(r.request().url()).searchParams.get("page"))
    return r.fulfill({
      json: {
        import: job,
        rows: [rows[current - 1]],
        pagination: { ...pagination, current_page: current, total_pages: 5, per_page: 1 },
      },
    })
  })
  await page.route("**/listing_reviews", (r) => r.abort())
  let count = 0
  await page.route("**/retail_imports/1/confirm", (r) => {
    count++
    const input = r.request().postDataJSON().rows
    expect(input).toHaveLength(count === 1 ? 2 : 1)
    expect(input[0].decision).toBe("separate")
    expect(input[0].corrections.protein_per_100g).toEqual(9.5)
    return r.fulfill({
      json: {
        results: input.map((v: { id: number }) => ({
          id: v.id,
          status: count === 1 && v.id === 2 ? "failed" : "created",
        })),
      },
    })
  })
  await page.goto("/imports/1")
  await login(page)
  for (let i = 1; i <= 2; i++) {
    await page.getByText("Review product", { exact: true }).click()
    await page.getByRole("combobox", { name: "Action" }).selectOption("new")
    await page.getByLabel("Protein (g)").fill("9,5")
    await page.getByText("Select for import").click()
    if (i === 1) await page.getByText("Next", { exact: true }).click()
  }
  const show = page.getByLabel("Show on this page")
  await show.selectOption("issues")
  await expect(page.getByText("2 of 100 selected across all pages · 0 shown")).toBeVisible()
  await expect(page.getByText("Edit selection")).toHaveCount(0)
  await show.selectOption("picked")
  await expect(page.getByText("2 of 100 selected across all pages · 1 shown")).toBeVisible()
  await page.getByText("Confirm import (2)").click()
  await expect(page.getByText(/Couldn’t publish/)).toBeVisible()
  await page.getByText("Confirm import (1)").click()
  await expect(page.getByText("created · 1", { exact: true })).toBeVisible()
  expect(count).toEqual(2)
})

test("identity review catches barcode conflicts and refuses stale corrections", async ({
  page,
}) => {
  await mock(page)
  const row = {
    ...rows[0],
    state: "published",
    linked_item_id: 7,
    revision: 12,
    proposal: { ...rows[0]!.proposal, barcode: "01234565" },
  }
  await page.route("**/retail_imports/1?*", (r) =>
    r.fulfill({ json: { import: job, rows: [row], pagination } }),
  )
  await page.route("**/items/7", (r) =>
    r.fulfill({ json: { item: { id: 7, name: "TOSTE", barcode: "5901234123457" } } }),
  )
  let conflict = true
  await page.route("**/listing_reviews", (r) => {
    expect(r.request().postDataJSON()).toEqual({ row_id: 1, revision: 12, decision: "separate" })
    if (conflict) {
      conflict = false
      return r.fulfill({ status: 400, json: { errors: { revision: "Reload" } } })
    }
    return r.fulfill({ json: { revision: 13 } })
  })
  await page.goto("/imports/1")
  await login(page)
  const published = page.getByText(/Published · 500 g · Regular €1.79/)
  await expect(published).toBeVisible()
  await published.click()
  await expect(page.getByText(/Per 100 g · Energy 220/)).toBeVisible()
  await published.click()
  for (let i = 0; i < 2; i++) {
    await page.getByText("Correct match").click()
    await expect(page.getByText(/Barcodes conflict/)).toBeVisible()
    await expect(page.getByText("Differences · Name, Barcode", { exact: true })).toBeVisible()
    await expect(page.locator('option[value="link"]')).toBeDisabled()
    await page.getByLabel("Decision").selectOption("separate")
    await page.getByText("Apply correction").click()
    if (i === 0) await page.getByText("Reload decision").click()
  }
  await expect(page.getByRole("dialog")).toHaveCount(0)
})

test("admin price checks keep stale data separate and isolate retailer failures", async ({
  page,
}) => {
  await mock(page)
  const price = {
    price_cents: 179,
    discount_price_cents: 111,
    available: true,
    checked_at: "2020-03-16T08:30:00Z",
    valid_until: "2020-03-17T20:00:00Z",
  }
  const report = {
    capacity: { listings: 2, interval_minutes: 15 },
    stale_after_hours: 48,
    refresh: { last_success_at: "2026-03-16T09:00:00Z", next_check_at: "2026-03-16T09:15:00Z" },
    listings: ["TOSTE duona", "Batonas"].map((original_name, i) => ({
      original_name,
      id: i + 1,
      source_url: url,
      store_id: 5,
      price,
      failure: i ? "unavailable" : null,
    })),
  }
  await page.route("**/stores/5/refresh_status?*", (r) =>
    r.fulfill({ json: { ...report, pagination } }),
  )
  await page.route("**/stores/1/refresh_status?*", (r) =>
    r.fulfill({ json: { ...report, listings: [], pagination } }),
  )
  await page.route("**/store_items/1/refresh", (r) => r.fulfill({ json: { outcome: "verified" } }))
  await page.route("**/store_items/1/prices?*", (r) =>
    r.fulfill({ json: { prices: [{ ...price, price_cents: 199 }] } }),
  )
  await page.route("**/store_items/2/refresh", (r) =>
    r.fulfill({ json: { outcome: "unavailable" } }),
  )
  await page.goto("/price-checks")
  await login(page)
  const store = page.getByRole("combobox", { name: "Store and area" })
  await store.selectOption("5")
  await expect(page.getByText(/Ended offer/)).toHaveCount(2)
  await expect(page.getByText(/Stale · Checked/)).toHaveCount(2)
  await page.getByLabel("TOSTE duona").check()
  await page.getByLabel("Batonas").check()
  await page.getByLabel("Show on this page").selectOption("failed")
  await expect(page.getByText(/2 selected on this page · 1 shown/)).toBeVisible()
  await expect(page.getByLabel("TOSTE duona")).toHaveCount(0)
  await page.getByLabel("Show on this page").selectOption("all")
  await page.getByText("Recheck selected (2)").click()
  await expect(page.getByText("Changed 1 · Unchanged 0 · Failed 1")).toBeVisible()
  await page.getByText("Retry failed checks (1)").click()
  await expect(page.getByText("Changed 0 · Unchanged 0 · Failed 1")).toBeVisible()
  await store.selectOption("1")
  await expect(page.getByRole("heading", { name: /Barbora/ })).toBeVisible()
  await expect(page.getByText(/Changed 1/)).toHaveCount(0)
})

test("preview does not silently assign a pack unit to ambiguous nutrition", async ({ page }) => {
  await mock(page)
  const proposal = {
    name: "Dressing",
    external_id: "38",
    package_volume_ml: 85,
    unverified_label: { calories: 18 },
  }
  await page.route("**/retail_imports/1?*", (r) =>
    r.fulfill({
      json: {
        import: job,
        rows: [{ ...rows[0], proposal }],
        pagination: { ...pagination, total_entries: 1 },
      },
    }),
  )
  await page.goto("/imports/1")
  await login(page)
  await expect(page.getByText(/Unit unconfirmed/)).toContainText("18")
  await page.getByText("Review product", { exact: true }).click()
  await page.getByRole("combobox", { name: "Action" }).selectOption("new")
  await expect(page.getByText(/These nutrition values need a unit/)).toBeVisible()
  await expect(page.getByText("Nutrition per 100 ml")).toHaveCount(0)
})
