import { expect, test, type Locator } from "@playwright/test"
import { bread, isolated, login, logout, register } from "./helpers"

test.beforeEach(async ({ page }) => isolated(page))

async function loadedPhoto(container: Locator, url: string) {
  const img = container.locator("img")
  await img.scrollIntoViewIfNeeded()
  await expect(img).toHaveAttribute("src", url)
  await expect(img).toHaveJSProperty("naturalWidth", 120)
  await expect(img).toHaveAttribute("referrerpolicy", "no-referrer")
  return img.boundingBox()
}

test("a photo follows a food from the catalog to a user's diary", async ({ page }, info) => {
  const name = "Pienas " + info.project.name + info.repeatEachIndex
  const url = "https://images.invalid/milk.svg"
  await page.route(url, (route) =>
    route.fulfill({
      contentType: "image/svg+xml",
      body: '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="160"><rect width="120" height="160" fill="blue"/></svg>',
    }),
  )
  await page.goto("/foods/new")
  await login(page)
  await page.getByLabel("Food name").fill(name)
  await page.getByLabel("Image URL").fill(url)
  await page.getByLabel("Energy (kcal)").fill("60")
  await page.getByText("Save food").click()
  await expect(page.getByText("Edit food")).toBeVisible()
  await logout(page)

  await page.goto("/foods")
  await register(page)
  await page.getByLabel("Search foods").fill(name)
  const tile = page.getByRole("button", { name: new RegExp(name) })
  const photo = await loadedPhoto(tile, url)
  const title = await tile.getByText(name).boundingBox()
  if (!photo || !title) throw new Error("Missing photo or title")
  expect(photo.width).toBeGreaterThan(140)
  expect(title.y).toBeGreaterThan(photo.y + photo.height)
  await tile.click()
  const hero = await loadedPhoto(page.locator(".selected-food .product-heading"), url)
  expect(hero?.width).toBeGreaterThanOrEqual(160)
  await expect(page.getByLabel("Meal", { exact: true })).toHaveCount(0)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await expect(page.getByLabel("Meal", { exact: true })).toBeVisible()
  await expect(page.getByText(/Manage|Edit food|Retire food/)).toHaveCount(0)
  const log = page.getByRole("button", { name: "Save to diary" })
  const weight = page.getByLabel("Weight (g)", { exact: true })
  await expect(weight).toHaveValue("100")
  await expect(log).toBeEnabled()
  await weight.clear()
  await expect(log).toBeDisabled()
  await weight.fill("100")
  await expect(log).toBeEnabled()
  let itemReads = 0
  page.on("request", (request) => {
    if (/\/api\/v1\/items\/\d+$/.test(request.url())) itemReads++
  })
  await log.click()
  const entry = page.getByRole("link", { name: new RegExp(name) })
  await expect(entry).toContainText("60 kcal")
  await page.reload()
  const thumbnail = await loadedPhoto(entry, url)
  expect(thumbnail?.width).toBeGreaterThanOrEqual(56)
  await expect(entry).toContainText("100 g")
  expect(itemReads).toBe(0)
  await page.getByRole("link", { name: "Edit portion" }).press("Enter")
  const editorPhoto = await loadedPhoto(page.locator(".entry-heading"), url)
  expect(editorPhoto?.width).toBeGreaterThanOrEqual(110)
})

test("food shortcuts keep their labels, icons and diary context on narrow screens", async ({
  page,
}) => {
  await page.setViewportSize({ width: 320, height: 760 })
  await page.goto("/foods?date=2026-03-29&meal=lunch")
  await register(page)
  const shortcut = (name: string) => page.getByRole("link", { name, exact: true })
  for (const name of ["Stores & offers", "Log a recipe"]) {
    const link = shortcut(name)
    await expect(link).toHaveText(name)
    await expect(link.locator('svg[aria-hidden="true"]')).toBeInViewport()
  }
  await expect(page.getByRole("button", { name: "Create food" })).toHaveCount(0)
  await shortcut("Stores & offers").click()
  await expect(page.getByRole("heading", { name: "Stores & offers" })).toBeVisible()
  await shortcut("Back to foods").click()
  await shortcut("Log a recipe").click()
  await expect(page.getByRole("heading", { name: "Choose a recipe" })).toBeVisible()
  const params = new URL(page.url()).searchParams
  expect(params.get("date")).toBe("2026-03-29")
  expect(params.get("meal")).toBe("lunch")
})

test("regular users can log foods but cannot open the creation form", async ({ page }) => {
  await page.goto("/")
  await register(page)
  for (const [name, base] of [
    ["Log food", "/add"],
    ["Foods", "/foods"],
  ] as const) {
    await page.getByRole("link", { name, exact: true }).click()
    await expect(page).toHaveURL(/\/foods(?:\?|$)/)
    await expect(page.locator(".food-grid")).toBeVisible()
    await expect(page.getByLabel("Search foods")).toBeVisible()
    await expect(page.getByRole("button", { name: "Create food" })).toHaveCount(0)
    await expect(page.getByRole("link", { name: /^(Add|Log) food$/ })).toHaveCount(0)
    await page.goto(base + "/new")
    await expect(page.getByText("Only admins can create foods")).toBeVisible()
    await expect(page.getByLabel("Food name")).toHaveCount(0)
  }
})

test("gallery and price picker show only known values and preserve distinct weights", async ({
  page,
}) => {
  const nuts = "Anakardžių riešutai ARIMEX"
  const olives = "Alyvuogės KALAMATA su kauliukais 300g/175g"
  const items = [
    { id: 1, name: nuts + ", 300g", package_weight_grams: 300, calories_per_100g: 603 },
    {
      id: 2,
      name: olives,
      package_weight_grams: 175,
      calories_per_100g: 114,
      favorite_count: 1234,
    },
    {
      id: 3,
      name: "Eggplant, 225 g",
      package_weight_grams: 225,
      calories_per_100g: null,
      protein_per_100g: 1,
    },
    { id: 4, name: "Cabbage", calories_per_100g: null },
    { id: 5, name: "Salt", package_weight_grams: 250, calories_per_100g: 0 },
  ]
  await page.route("**/api/v1/items?*", (route) =>
    route.fulfill({
      json: {
        items,
        pagination: { current_page: 1, total_pages: 1, total_entries: items.length },
      },
    }),
  )
  await page.route("**/api/v1/items/3", (route) => route.fulfill({ json: { item: items[2] } }))
  await page.goto("/foods")
  await register(page)
  const eggplant = page.getByRole("button", { name: /Eggplant/ })
  async function checkLabels() {
    const card = page.getByRole("button", { name: /Anakardžių/ })
    await expect(card.getByText(nuts, { exact: true })).toBeVisible()
    await expect(card.getByText("300 g · 603 kcal per 100 g")).toBeVisible()
    await expect(page.getByText(olives, { exact: true })).toBeVisible()
    await expect(page.getByRole("button", { name: "Favorite food, 1234 favorites" })).toHaveText(
      "1234",
    )
    await expect(eggplant.locator("small")).toHaveText("225 g")
    const cabbage = page.getByRole("button", { name: "Cabbage", exact: true })
    await expect(cabbage).toBeVisible()
    await expect(cabbage.locator("small")).toHaveCount(0)
    await expect(page.getByText("250 g · 0 kcal per 100 g", { exact: true })).toBeVisible()
  }
  await checkLabels()
  await eggplant.click()
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  const portion = page.locator(".portion-form > .values")
  await expect(portion.locator(".protein dd")).toHaveText("1 g")
  await page.getByRole("button", { name: "Whole pack, 225 g" }).click()
  await expect(portion.locator(".calories dd")).toHaveText("Unknown")
  await expect(portion.locator(".protein dd")).toHaveText("2.25 g")
  const nutritionLabel = page.locator(".nutrition-label")
  await expect(nutritionLabel.locator(".values")).toBeHidden()
  await nutritionLabel.getByText("Nutrition per 100 g").click()
  await expect(nutritionLabel.locator(".calories dd")).toHaveText("Unknown")
  await expect(nutritionLabel.locator(".protein dd")).toHaveText("1 g")
  await page.goto("/prices")
  await page.getByRole("button", { name: "Find a food to compare" }).click()
  await page.setViewportSize({ width: 320, height: 700 })
  await checkLabels()
  const label = await page.getByText(olives, { exact: true }).boundingBox()
  const heart = await page
    .getByRole("button", { name: "Favorite food, 1234 favorites" })
    .boundingBox()
  if (!label || !heart) throw new Error("Missing picker label or favorite count")
  expect(label.x + label.width).toBeLessThanOrEqual(heart.x)
  expect(heart.x + heart.width).toBeLessThanOrEqual(320)
})

test("a late photo failure leaves food details in place", async ({ page }) => {
  const url = "https://images.invalid/delayed"
  await page.route("**/api/v1/items/44", (route) =>
    route.fulfill({
      json: { item: { id: 44, name: "Apple", image_url: url, calories_per_100g: 50 } },
    }),
  )
  let release!: () => void
  const pause = new Promise<void>((resolve) => {
    release = resolve
  })
  await page.route(url, async (route) => {
    await pause
    await route.fulfill({ status: 404, contentType: "text/plain", body: "Image not found" })
  })

  await page.goto("/foods/44", { waitUntil: "domcontentloaded" })
  const photo = page.locator(".photo-hero")
  await expect(photo.locator("img")).toBeVisible()
  const label = page.getByRole("heading", { name: "Nutrition per 100 g" })
  await expect(label).toBeVisible()
  await page.evaluate(() => document.fonts.ready)
  const top = () => label.evaluate((el) => el.getBoundingClientRect().top)
  const before = await top()
  release()
  await expect(photo.locator("svg")).toBeVisible()
  expect(Math.abs((await top()) - before)).toBeLessThan(1)
})

test("failed and missing photos leave selectable foods with an icon", async ({ page }) => {
  await page.route("https://images.invalid/missing", (route) =>
    route.fulfill({ status: 404, contentType: "text/plain", body: "Image not found" }),
  )
  await page.goto("/foods")
  await register(page)
  for (const name of ["Avižiniai", "Šokoladas"]) {
    await page.getByLabel("Search foods").fill(name)
    const tile = page.getByRole("button", { name: new RegExp(name) })
    // Lazy photos load when their frame enters the viewport, even for very tall tiles.
    await tile.locator(".food-photo").scrollIntoViewIfNeeded()
    await expect(tile.locator("svg")).toBeVisible()
    await expect(tile.locator("img")).toHaveCount(0)
    await tile.click()
    await page.getByRole("button", { name: "Log food", exact: true }).click()
    await expect(page.getByRole("button", { name: "Save to diary" })).toBeVisible()
    if (name === "Šokoladas") {
      await expect(page.getByText(/No nutrition label available/)).toBeVisible()
      await page.getByLabel("Weight (g)", { exact: true }).fill("25")
      await expect(page.getByRole("button", { name: "Save to diary" })).toBeEnabled()
      await page.getByLabel("Weight (g)", { exact: true }).clear()
    }
    await page.getByText("Back to foods").click()
    await expect(page.getByLabel("Search foods")).toBeVisible()
  }
})

test("old links keep the diary context, and only admins can manage a food", async ({ page }) => {
  const context = "?date=2026-03-29&meal=lunch"
  await page.goto("/add" + context)
  await register(page)
  await expect(page).toHaveURL("/foods" + context)
  await bread(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await expect(page.getByLabel("Date", { exact: true })).toHaveValue("2026-03-29")
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  const foodPath = new URL(page.url()).pathname
  await page.goto(foodPath.replace("/foods/", "/add/") + context)
  await expect(page).toHaveURL(foodPath + context)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await expect(page.getByLabel("Measure")).toHaveValue("grams")
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  for (const path of ["/manage", "/edit"]) {
    await page.goto(foodPath + path)
    await expect(page.getByText("Only admins can manage this food")).toBeVisible()
    await expect(page.getByRole("button", { name: /Edit food|Retire food|Save food/ })).toHaveCount(
      0,
    )
  }
})

test("page and search links survive refresh, history and opening a portion", async ({ page }) => {
  await page.goto("/foods?date=2026-03-29&meal=lunch&search=Test+food&page=2")
  await register(page)
  const search = page.getByLabel("Search foods")
  const pager = page.getByRole("group", { name: "Pagination" })
  await expect(search).toHaveValue("Test food")
  await expect(pager).toContainText("2 of 5")
  // Earlier tests and other users can change popularity, including the first item on a page.
  const secondPage = page.getByRole("button", { name: /Test food 0\d\d/ }).first()
  await expect(secondPage).toBeVisible()
  const name = await secondPage.locator("strong").innerText()
  await page.getByRole("button", { name: "Next", exact: true }).click()
  await expect(pager).toContainText("3 of 5")
  await expect(page).toHaveURL(/page=3/)
  await page.reload()
  await expect(pager).toContainText("3 of 5")
  await page.goBack()
  await expect(pager).toContainText("2 of 5")
  await expect(secondPage.locator("strong")).toHaveText(name)
  await secondPage.click()
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  await page.reload()
  await page.getByText("Back to foods").click()
  await expect(pager).toContainText("2 of 5")
  await search.fill("Ruginė duona 100%_")
  await expect(page.getByRole("button", { name: /Ruginė/ })).toBeVisible()
  const url = new URL(page.url())
  expect(url.searchParams.has("page")).toBe(false)
  expect(url.searchParams.get("search")).toBe("Ruginė duona 100%_")
  await page.getByRole("button", { name: "Clear search" }).click()
  await expect(page).toHaveURL("/foods?date=2026-03-29&meal=lunch")
})

test("an admin can label milk by volume and log and edit it in ml", async ({ page }) => {
  await page.goto("/foods")
  await login(page)
  await page.getByRole("button", { name: "Create food" }).click()
  const name = "Milk " + Date.now()
  await page.getByLabel("Food name").fill(name)
  await page.getByLabel("Net volume").fill("500")
  await page.getByLabel("Label basis").selectOption("ml")
  await page.getByLabel("Energy (kcal)").fill("52")
  await page.getByRole("button", { name: "Save food" }).click()
  // The editor already has “Nutrition per 100 ml” while the save is in flight.
  await expect(page.getByRole("heading", { name, exact: true })).toBeVisible()
  await expect(
    page.getByRole("heading", { name: "Nutrition per 100 ml", exact: true }),
  ).toBeVisible()
  await logout(page)
  await page.goto("/foods")
  await register(page)
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await expect(page.getByLabel("Volume (ml)")).toHaveValue("100")
  await expect(page.getByRole("heading", { name: "Nutrition per 100 ml" })).toBeVisible()
  await expect(page.getByText("52 kcal", { exact: true })).toBeVisible()
  await expect(page.getByRole("button", { name: "Save to diary", exact: true })).toBeEnabled()
  await page.getByRole("button", { name: "Whole pack, 500 ml" }).click()
  await expect(page.getByText("260 kcal", { exact: true })).toBeVisible()
  await page.getByRole("button", { name: "Half pack, 250 ml" }).click()
  await expect(page.getByLabel("Volume (ml)")).toHaveValue("250")
  await expect(page.getByText("130 kcal", { exact: true })).toBeVisible()
  await page.getByRole("button", { name: "Save to diary", exact: true }).click()
  await expect(page.getByRole("status").filter({ hasText: name })).toContainText("250 ml")
  await page.getByRole("link", { name: "Edit portion", exact: true }).press("Enter")

  await page.getByLabel("Volume (ml)").fill("150")
  await page.getByRole("button", { name: "Save changes" }).click()
  await expect(page.getByRole("link", { name: new RegExp(name) }).first()).toContainText("150 ml")
})

test("jumping to a food page validates input and preserves context", async ({ page }) => {
  await page.goto("/foods?meal=lunch&search=Test+food")
  await register(page)
  const pager = page.getByRole("group", { name: "Pagination" })
  const jump = pager.getByRole("button", { name: /Go to page/ })
  if ((page.viewportSize()?.width ?? 0) > 900) {
    await pager.getByRole("button", { name: "Page 5", exact: true }).click()
    await expect(pager).toContainText("5 of 5")
  }
  await page.setViewportSize({ width: 320, height: 700 })
  await jump.click()
  const input = pager.getByRole("textbox", { name: "Go to page" })
  await expect(input).toBeFocused()
  for (const invalid of ["0", "6", "2.5", "2e0"]) {
    await input.fill(invalid)
    await input.press("Enter")
    await expect(pager.getByRole("alert")).toBeVisible()
  }
  await input.press("Escape")
  await expect(jump).toBeFocused()
  await jump.click()
  await input.fill("4")
  await pager.getByRole("button", { name: "Go", exact: true }).click()
  await expect(page).toHaveURL("/foods?meal=lunch&search=Test+food&page=4")
  await expect(pager).toContainText("4 of 5")
  await jump.click()
  await input.fill("1")
  await input.press("Enter")
  await expect(page).toHaveURL("/foods?meal=lunch&search=Test+food")
  await page.goBack()
  await expect(pager).toContainText("4 of 5")
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})

test("submitting a search resets pagination and preserves the meal", async ({ page }) => {
  await isolated(page)
  await page.goto("/foods?page=2&meal=lunch")
  await register(page)
  const input = page.getByLabel("Search foods")
  await input.waitFor()
  const queries: string[] = []
  page.on("request", (r) => {
    const u = new URL(r.url())
    if (u.pathname === "/api/v1/items" && u.searchParams.get("search"))
      queries.push(u.searchParams.get("search")!)
  })
  await input.fill("rugine")
  await input.press("Enter")
  await expect(page.getByRole("button", { name: /Ruginė/ })).toBeVisible()
  expect(queries).toEqual(["rugine"])
  await expect(page).toHaveURL(/foods\?meal=lunch&search=rugine$/)
  await page.getByLabel("Clear search").click()
  await expect(page).toHaveURL(/foods\?meal=lunch$/)
})

test("catalog management is private even on a direct link", async ({ page }) => {
  const reads: string[] = []
  page.on("request", (r) => {
    if (r.url().includes("/catalog_runs")) reads.push(r.url())
  })
  await page.goto("/catalog")
  await register(page)
  await expect(page.getByText("Page not found")).toBeVisible()
  await page.goto("/prices")
  await expect(page.getByRole("heading", { name: "Stores & offers" })).toBeVisible()
  await expect(page.getByRole("link", { name: "Catalog dashboard" })).toHaveCount(0)
  expect(reads).toEqual([])
})

test("photo indexing updates in place and retries failures only after the run stops", async ({
  page,
}) => {
  const store = { source: "barbora", total: 22000, indexed: 13000, failed: 2, blocked: false }
  const index = {
    state: "running",
    retrying: false,
    unsupported: 3,
    eta_seconds: 75,
    stores: [store],
  }
  let retries = 0
  await page.route("**/api/v1/catalog_runs", (route) =>
    route.fulfill({ json: { runs: [], photo_index: index } }),
  )
  await page.route("**/catalog_runs/retry_photos", (route) => {
    expect(route.request().method()).toBe("POST")
    expect(route.request().postDataJSON()).toEqual({})
    retries++
    Object.assign(index, { state: "running", retrying: true })
    Object.assign(store, { retry_total: 2, retried: 1 })
    return route.fulfill({ status: 202, json: { photo_index: index } })
  })
  await page.goto("/catalog")
  await login(page)
  await page.setViewportSize({ width: 320, height: 680 })
  const card = page.getByRole("article", { name: "Photo indexing" })
  const retry = card.getByRole("button", { name: "Retry failed photos (2)" })
  await expect(card.getByRole("progressbar")).toHaveAttribute("value", "13002")
  await expect(card).toContainText("About 2 min left")
  await expect(retry).toHaveCount(0)
  await card.getByText("By store").click()
  await expect(card.getByText("Barbora")).toBeVisible()
  await expect(card).toContainText("2 failed · 8,998 remaining")
  await expect(card).toContainText("3 unsupported photo links")
  Object.assign(index, { state: "completed", eta_seconds: null })
  store.indexed = 21998
  await expect(retry).toBeVisible()
  await expect(card.getByText("Barbora")).toBeVisible()
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
  await retry.click()
  await expect(card).toContainText("1 of 2 retried")
  await expect(retry).toHaveCount(0)
  Object.assign(index, { state: "completed" })
  Object.assign(store, { indexed: 22000, failed: 0 })
  await page.reload()
  await expect(card.getByRole("status")).toHaveText("completed")
  await expect(card).toContainText("22,000 of 22,000 checked")
  await expect(retry).toHaveCount(0)
  expect(retries).toBe(1)
})

test("catalog dashboard previews, confirms publication and manages a checkpoint", async ({
  page,
}) => {
  const sample = {
    id: 82,
    source: "rimi",
    operation: "import",
    dry_run: true,
    state: "running",
    failure: null,
    discovered: true,
    total: 90,
    done: 30,
    eta_seconds: 80,
    resumable: false,
    counts: { created: 29, review: 1, pending: 60 },
  }
  let runs: (typeof sample)[] = []
  const writes: unknown[] = []
  await page.route("**/api/v1/catalog_runs", (r) => {
    if (r.request().method() === "POST") {
      const body = r.request().postDataJSON()
      writes.push(body)
      runs = [{ ...sample, ...body }]
    }
    return r.fulfill({ json: { runs } })
  })
  await page.route("**/api/v1/catalog_runs/82/*", (r) => {
    const action = r.request().url().split("/").pop()
    runs = [
      {
        ...sample,
        state: action === "resume" ? "running" : action === "pause" ? "paused" : "cancelled",
        resumable: action === "pause",
      },
    ]
    return r.fulfill({ json: { run: runs[0] } })
  })
  const pagination = { current_page: 1, total_pages: 1, total_entries: 1, per_page: 10 }
  await page.route("**/catalog_runs/duplicates?*", (r) =>
    r.fulfill({
      json: {
        groups: [
          {
            items: [
              { id: 7, name: "Bread 1 kg" },
              { id: 8, name: "Bread 1000 g" },
            ],
            differences: ["salt_per_100g"],
          },
        ],
        pagination,
      },
    }),
  )
  await page.route("**/catalog_runs/82?*", (r) =>
    r.fulfill({
      json: {
        entries: [
          {
            id: 1,
            name: "Brioche",
            external_id: "BR1",
            outcome: "review",
            url: "https://barbora.lt/p/brioche",
          },
        ],
        pagination,
      },
    }),
  )
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await page.goto("/prices")
  await login(page)
  await page.getByRole("link", { name: "Catalog dashboard" }).click()
  await expect(page.getByText("No open runs")).toBeVisible()
  const task = page.getByRole("combobox", { name: "Task", exact: true })
  await task.selectOption("recover_nutrition")
  await expect(page.getByText(/Only fill missing nutrients/)).toBeVisible()
  await task.selectOption("find_nutrition")
  await expect(page.getByText(/Similar names need review/)).toBeVisible()
  await task.selectOption("import")
  await page.getByRole("combobox", { name: "Store", exact: true }).selectOption("rimi")
  await button("Preview").click()
  await expect(page.getByText("30 of 90 checked")).toBeVisible()
  await page.evaluate(() => window.scrollTo(0, 0))
  await expect(button("Pause")).toBeInViewport()
  await expect(page.getByRole("combobox", { name: "Store", exact: true })).toHaveValue("rimi")
  expect(writes).toEqual([{ operation: "import", source: "rimi", dry_run: true }])
  await expect(page.getByText("About 2 min left")).toBeVisible()
  await button("View listings").click()
  await expect(page.getByRole("link", { name: "Brioche" })).toHaveAttribute(
    "href",
    "https://barbora.lt/p/brioche",
  )
  await button("Pause").click()
  await button("Resume").click()
  await button("Pause").click()
  await button("Cancel run").click()
  await button("Confirm cancellation").click()
  await page.getByRole("combobox", { name: "Task", exact: true }).selectOption("refresh_prices")
  await button("Apply changes…").click()
  await button("Back").click()
  expect(writes).toHaveLength(1)
  await button("Apply changes…").click()
  await button("Confirm run").click()
  await expect(button("Pause")).toBeVisible()
  expect(writes[1]).toEqual({ operation: "refresh_prices", source: "rimi", dry_run: false })
  await button("Check for duplicates").click()
  await expect(page.getByText("Different values for salt.")).toBeVisible()
  await page.setViewportSize({ width: 320, height: 620 })
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})
