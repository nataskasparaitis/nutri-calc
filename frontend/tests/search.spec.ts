import { test, expect } from "@playwright/test"
import { isolated, login, register } from "./helpers"

test.beforeEach(async ({ page }) => isolated(page))

test("a whole split brand beats a prefix even with an implicit pack size", async ({
  page,
}, info) => {
  await page.goto("/foods")
  await login(page)
  const headers = { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin }
  const suffix = info.project.name
  for (const [label, weight] of [
    ["Pikniko duonelės", 200],
    ["Sūrio lazdelės PIK-NIK", 140],
  ] as const) {
    const response = await page.request.post("/api/v1/items", {
      headers,
      data: { name: label + " " + suffix, package_weight_grams: weight },
    })
    expect(response.ok()).toBe(true)
  }
  const search = page.getByLabel("Search foods")
  await search.fill("piknik " + suffix)
  const cheese = page.getByRole("button", { name: /Sūrio lazdelės PIK-NIK/ })
  await expect(cheese).toBeVisible()
  await expect(
    page.getByRole("button", { name: /Sūrio lazdelės|Pikniko duonelės/ }).first(),
  ).toContainText("PIK-NIK")
  await search.fill("piknki " + suffix + " 140")
  await expect(page).toHaveURL(/search=piknki/)
  await expect(page.getByText(/Pikniko duonelės/)).toHaveCount(0)
  await expect(cheese).toBeVisible()
  await page.reload()
  await expect(cheese).toBeVisible()
})

test("searches recipe titles and descriptions in the current collection and restores URL state", async ({
  page,
}) => {
  await page.goto("/recipes")
  await register(page)
  const headers = { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin }
  const id = (await (await page.request.get("/api/v1/session")).json()).user.id
  const root = "/api/v1/users/" + id
  for (const name of ["Varškės apkepas", "Pyragas"]) {
    const response = await page.request.post(root + "/recipes", {
      headers,
      data: { name, category: "dessert", description: name === "Pyragas" ? "Su obuoliais" : "" },
    })
    const recipe = (await response.json()).recipe
    const saved = await page.request.post(root + "/favorite_recipes", {
      headers,
      data: { recipe_id: recipe.id },
    })
    expect(saved.ok()).toBe(true)
  }

  await page.goto("/recipes?meal=lunch&category=dessert&page=2")
  const input = page.getByLabel("Name or description")
  const cards = page.getByRole("article")
  await input.fill("apkpeas")
  await expect(page).toHaveURL(/search=apkpeas/)
  await expect(input).toBeFocused()
  await expect(cards).toHaveCount(1)
  await expect(cards).toContainText("Varškės apkepas")
  const params = new URL(page.url()).searchParams
  expect(params.has("page")).toBe(false)
  expect(params.get("meal")).toBe("lunch")
  expect(params.get("category")).toBe("dessert")
  await page.reload()
  await expect(input).toHaveValue("apkpeas")
  await expect(cards).toHaveCount(1)
  await page.getByRole("button", { name: "Favorites", exact: true }).click()
  await expect(input).toHaveValue("")
  await expect(cards).toHaveCount(2)
  await input.fill("obuoliaisx")
  await expect(cards).toHaveCount(1)
  await expect(cards).toContainText("Pyragas")
  await input.fill("xyzxyz")
  await input.press("Enter")
  await expect(page.getByText("No recipes found")).toBeVisible()
  await page.setViewportSize({ width: 320, height: 680 })
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
  await page.getByRole("button", { name: "Clear search" }).click()
  await expect(cards).toHaveCount(2)
  await expect(page).toHaveURL(/view=favorites/)
})

test("live popular search keeps the active filters and cancels outdated results", async ({
  page,
}) => {
  const base =
    "/recipes/popular?date=2026-03-16&meal=lunch&log=1&category=dessert&min_protein=20&page=2"
  await page.route("**/public_recipes?*", async (route) => {
    const params = new URL(route.request().url()).searchParams
    const name = params.get("search") ?? "All desserts"
    if (name === "pear") await new Promise((r) => setTimeout(r, 450))
    await route.fulfill({
      json: {
        recipes: [{ id: 2, name, favorite_count: 2 }],
        pagination: {
          current_page: Number(params.get("page") ?? 1),
          per_page: 20,
          total_entries: 21,
          total_pages: 2,
        },
      },
    })
  })
  await page.goto(base)
  await register(page)
  const input = page.getByLabel("Name or description")
  const card = page.getByRole("article")
  await expect(card).toContainText("All desserts")
  const slow = page.waitForRequest(
    (r) =>
      r.url().includes("public_recipes?") && new URL(r.url()).searchParams.get("search") === "pear",
  )
  await input.fill("pear")
  const initial = await slow
  const filters = Object.fromEntries(new URL(initial.url()).searchParams)
  expect(filters).toMatchObject({ page: "1", category: "dessert", min_protein: "20" })
  await input.fill("apple ")
  await expect(page).toHaveURL(/search=apple/)
  await expect(input).toBeFocused()
  await expect(input).toHaveValue("apple ")
  await input.pressSequentially("pie")
  await expect(card).toContainText("apple pie")
  await expect(input).toBeFocused()
  await expect(page).toHaveURL(/meal=lunch/)
  await expect(page).toHaveURL(/log=1/)
  await page.getByRole("button", { name: "Next" }).click()
  await expect(page).toHaveURL(/page=2/)
  await page.goBack()
  await expect(page).not.toHaveURL(/page=2/)
  await expect(input).toHaveValue("apple pie")
  await input.press("Escape")
  await expect(card).toContainText("All desserts")
  await expect(page).toHaveURL(/min_protein=20/)
  await expect(page).not.toHaveURL(/search=/)
})
