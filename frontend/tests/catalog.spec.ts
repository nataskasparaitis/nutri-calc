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
  await expect(page.getByLabel("Meal", { exact: true })).toBeVisible()
  await expect(page.getByText(/Manage|Edit food|Retire food/)).toHaveCount(0)
  const log = page.getByRole("button", { name: "Log food" })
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
  expect(thumbnail?.width).toBeLessThanOrEqual(44)
  await expect(entry).toContainText("100 g")
  expect(itemReads).toBe(0)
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
    await expect(page.getByRole("button", { name: "Log food" })).toBeVisible()
    await page.getByText("Back to foods").click()
  }
})

test("old links keep the diary context, and only admins can manage a food", async ({ page }) => {
  const context = "?date=2026-03-29&meal=lunch"
  await page.goto("/add" + context)
  await register(page)
  await expect(page).toHaveURL("/foods" + context)
  await bread(page)
  await expect(page.getByLabel("Date", { exact: true })).toHaveValue("2026-03-29")
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  const foodPath = new URL(page.url()).pathname
  await page.goto(foodPath.replace("/foods/", "/add/") + context)
  await expect(page).toHaveURL(foodPath + context)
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
  await expect(page.getByRole("button", { name: /Test food 020/ })).toBeVisible()
  await page.getByRole("button", { name: "Next", exact: true }).click()
  await expect(pager).toContainText("3 of 5")
  await expect(page).toHaveURL(/page=3/)
  await page.reload()
  await expect(pager).toContainText("3 of 5")
  await page.goBack()
  await expect(pager).toContainText("2 of 5")
  await page.getByRole("button", { name: /Test food 020/ }).click()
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

test("submitting a search resets pagination and preserves the meal", async ({
  page,
}) => {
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
