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
  const submit = page.getByRole("button", { name: "Search", exact: true })
  const cards = page.getByRole("article")
  await input.fill("apkpeas")
  await input.press("Enter")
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
  await submit.click()
  await expect(cards).toHaveCount(1)
  await expect(cards).toContainText("Pyragas")
  await input.fill("xyzxyz")
  await submit.click()
  await expect(page.getByText("No recipes found")).toBeVisible()
  await page.setViewportSize({ width: 320, height: 680 })
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
  await page.getByRole("button", { name: "Clear search" }).click()
  await expect(cards).toHaveCount(2)
  await expect(page).toHaveURL(/view=favorites/)
})
