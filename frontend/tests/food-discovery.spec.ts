import { test, expect, type Page } from "@playwright/test"
import { isolated, register, bread } from "./helpers"

test.beforeEach(async ({ page }) => {
  await isolated(page)
})

const button = (page: Page, name: string) => page.getByRole("button", { name, exact: true })
const field = (page: Page) => page.getByLabel("Search foods")
const heart = (page: Page) => page.getByRole("button", { name: /^Favorite food/ })

test("guests can inspect nutrition without any private requests and sign in on the same food", async ({
  page,
}) => {
  const privateRequests: string[] = []
  page.on("request", (request) => {
    if (request.url().includes("/api/v1/users/")) privateRequests.push(request.url())
  })
  await page.goto("/")
  await page.getByRole("link", { name: "Browse foods without an account" }).click()
  await expect(field(page)).toBeVisible()
  await page.goto("/foods?view=favorites&search=rugine")
  await expect(button(page, "Favorites")).toHaveCount(0)
  await expect(heart(page)).toHaveCount(0)
  await page.getByRole("button", { name: /Ruginė/ }).click()
  await expect(page.getByRole("heading", { name: "Nutrition per 100 g" })).toBeVisible()
  await expect(page.getByText("220 kcal", { exact: true })).toBeVisible()
  await expect(page.getByRole("button", { name: /Log food|Manage|Favorite food/ })).toHaveCount(0)
  await expect(page.getByLabel("Weight (g)", { exact: true })).toHaveCount(0)
  expect(privateRequests).toEqual([])
  const url = page.url()
  await register(page)
  await expect(page).toHaveURL(url)
  await expect(heart(page)).toBeEnabled()
  await expect(button(page, "Manage")).toHaveCount(0)
  await expect(page.getByLabel("Meal", { exact: true })).toHaveCount(0)
  await button(page, "Log food").click()
  await expect(page.getByLabel("Weight (g)", { exact: true })).toHaveValue("100")
})

async function favoriteBread(page: Page) {
  await page.goto("/foods?date=2026-03-29&meal=lunch")
  await register(page)
  await bread(page)
  await expect(page.getByRole("heading", { name: /Ruginė/ })).toBeVisible()
  await expect(heart(page)).toBeEnabled()
  await heart(page).click()
  await expect(heart(page)).toHaveAttribute("aria-pressed", "true")
}

test("search stays scoped through reload and drill-down, with an explicit way to widen it", async ({
  page,
  isMobile,
}) => {
  await favoriteBread(page)
  await button(page, "Back to foods").click()
  await button(page, "Favorites").click()
  await field(page).fill("aviziniai")
  await expect(field(page)).toHaveValue("aviziniai")
  await expect(page.getByText("No matching favorites")).toBeVisible()
  await expect(page.getByRole("button", { name: /Avižiniai dribsniai/ })).toHaveCount(0)
  await expect(button(page, "Favorites")).toHaveAttribute("aria-pressed", "true")
  await button(page, "Search all foods").click()
  await expect(field(page)).toHaveValue("aviziniai")
  await expect(page.getByRole("button", { name: /Avižiniai dribsniai/ })).toBeVisible()
  await button(page, "Favorites").click()
  await field(page).fill("rugine")
  await expect(page).toHaveURL(/search=rugine/)
  await page.reload()
  await expect(field(page)).toHaveValue("rugine")
  await expect(button(page, "Favorites")).toHaveAttribute("aria-pressed", "true")
  await page.getByRole("button", { name: /Ruginė/ }).click()
  await button(page, "Log food").click()
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  await button(page, "Save to diary").click()
  const row = page.locator("a.log")
  await row.click()
  await expect(page).toHaveURL(/\/foods\/\d+/)
  await expect(page.getByLabel("Meal", { exact: true })).toHaveCount(0)
  await expect(heart(page)).toHaveAttribute("aria-pressed", "true")
  await heart(page).click()
  await expect(heart(page)).toHaveAttribute("aria-pressed", "false")
  await button(page, "Back to diary").click()
  await expect(page.getByLabel("Diary date")).toHaveValue("2026-03-29")
  await expect(row).toContainText("100 g")
  if (!isMobile) await row.hover()
  await page.getByRole("link", { name: "Edit portion" }).click()
  await expect(page).toHaveURL(/\/entries\/\d+/)
})

test("choose from favorites, inspect, return and add, then edit or remove an ingredient independently", async ({
  page,
  isMobile,
}) => {
  await favoriteBread(page)
  await page.goto("/recipes")
  await button(page, "New recipe").click()
  await page.getByLabel("Recipe name").fill("Test salad")
  await page.getByLabel("Who can view this recipe?").selectOption("public")
  await button(page, "Create recipe").click()
  const share = page.getByLabel("Public link")
  await expect(share).toBeVisible()
  const recipe = page.url()
  if (isMobile) await page.setViewportSize({ width: 320, height: 680 })
  const url = await share.inputValue()
  const fieldBox = await share.boundingBox()
  const buttonBox = await button(page, "Copy link").boundingBox()
  expect(
    fieldBox &&
      buttonBox &&
      (fieldBox.x + fieldBox.width <= buttonBox.x || fieldBox.y + fieldBox.height <= buttonBox.y),
  ).toBe(true)
  await page.evaluate(() => {
    Object.defineProperty(navigator, "clipboard", {
      configurable: true,
      value: {
        writeText: async (value: string) => {
          document.body.dataset.copied = value
        },
      },
    })
  })
  await button(page, "Copy link").click()
  await expect(page.locator("body")).toHaveAttribute("data-copied", url)
  await button(page, "Add ingredient").click()
  await button(page, "Favorites").click()
  await field(page).fill("aviziniai")
  await expect(page.getByText("No matching favorites")).toBeVisible()
  await field(page).fill("rugine")
  const food = page.getByRole("button", { name: /Ruginė/ })
  await food.click()
  await expect(page).toHaveURL(/\/foods\/\d+/)
  await expect(page.getByText("Nutrition per 100 g")).toBeVisible()
  await button(page, "Back to ingredients").click()
  await expect(field(page)).toHaveValue("rugine")
  await expect(button(page, "Favorites")).toHaveAttribute("aria-pressed", "true")
  await food.click()
  await button(page, "Add ingredient").click()
  await button(page, "Save ingredient").click()
  await expect(page).toHaveURL(recipe)
  const ingredient = page.locator(".recipe-ingredient")
  await ingredient.getByRole("link").click()
  await expect(heart(page)).toHaveAttribute("aria-pressed", "true")
  await button(page, "Back to recipe").click()
  await expect(ingredient).toContainText("100 g")
  if (!isMobile) await ingredient.hover()
  const edit = ingredient.getByRole("button", { name: /Edit Ruginė/ })
  await expect(edit).toHaveCSS("opacity", "1")
  await edit.click()
  await page.getByLabel("Ingredient weight (g)").fill("70")
  await button(page, "Save ingredient").click()
  await expect(ingredient).toContainText("70 g")
  if (!isMobile) await ingredient.hover()
  await ingredient.getByRole("button", { name: /Remove Ruginė/ }).click()
  await button(page, "Cancel").click()
  await expect(ingredient).toContainText("70 g")
  await ingredient.getByRole("button", { name: /Remove Ruginė/ }).press("Enter")
  await button(page, "Remove").click()
  await expect(ingredient).toHaveCount(0)
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(
    true,
  )
})

test("choosing an ingredient that is already on page two opens its saved amount", async ({
  page,
}) => {
  await page.goto("/recipes")
  await register(page)
  const { user } = await (await page.request.get("/api/v1/session")).json()
  const url = "/api/v1/users/" + user.id + "/recipes"
  const headers = { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin }
  const { recipe } = await (
    await page.request.post(url, { headers, data: { name: "Long recipe" } })
  ).json()
  const path = url + "/" + recipe.id + "/recipe_items"
  const { items } = await (
    await page.request.get("/api/v1/items?search=Test+food&per_page=21")
  ).json()
  expect(items).toHaveLength(21)
  for (const item of items) {
    const response = await page.request.post(path, {
      headers,
      data: { item_id: item.id, grams: 35 },
    })
    expect(response.ok()).toBe(true)
  }
  await page.goto("/recipes/" + recipe.id)
  await expect(page.locator(".recipe-ingredient")).toHaveCount(20)
  await button(page, "Add ingredient").click()
  const chosen = items[20]
  await field(page).fill(chosen.name)
  await page.getByRole("button", { name: new RegExp(chosen.name) }).click()
  await button(page, "Edit ingredient").click()
  const weight = page.getByLabel("Ingredient weight (g)")
  await expect(weight).toHaveValue("35")
  await weight.fill("45")
  await button(page, "Save ingredient").click()
  await expect(page.locator(".recipe-ingredient")).toHaveCount(20)
  const last = await (await page.request.get(path + "?page=2")).json()
  expect(last.pagination.total_entries).toBe(21)
  expect(last.recipe_items[0].grams).toBe(45)
})
