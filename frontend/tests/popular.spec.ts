import { test, expect } from "@playwright/test"
import { isolated, register } from "./helpers"

test("popular recipes keep server rank and page, restore focus and refresh favorite counts", async ({
  page,
}) => {
  await isolated(page)
  let saved = false
  const recipe = { id: 8, name: "Granola", ingredients: [], total: {}, weight_grams: 0 }
  await page.route("**/public_recipes?*", (route) => {
    const n = Number(new URL(route.request().url()).searchParams.get("page"))
    return route.fulfill({
      json: {
        recipes:
          n === 1
            ? [
                { id: 2, name: "Soup", favorite_count: 4 },
                { id: 4, name: "Apples", favorite_count: 4 },
              ]
            : [{ ...recipe, favorite_count: saved ? 3 : 2 }],
        pagination: { current_page: n, total_pages: 2, total_entries: 21, per_page: 20 },
      },
    })
  })
  await page.route("**/public_recipes/8", (route) => route.fulfill({ json: { recipe } }))
  await page.route("**/favorite_recipes/membership?*", (route) =>
    route.fulfill({
      json: { memberships: saved ? { 8: 52 } : {}, favorite_id: saved ? 52 : null },
    }),
  )
  await page.route("**/favorite_recipes", (route) => {
    saved = true
    return route.fulfill({ status: 201, json: { favorite_recipe: { id: 52, recipe } } })
  })
  await page.goto("/recipes")
  await register(page)
  await page.getByRole("link", { name: "Popular recipes" }).click()
  await expect(page.getByRole("article").first()).toContainText("Soup")
  await page.getByRole("button", { name: "Next" }).click()
  const heart = page
    .getByRole("article")
    .filter({ hasText: "Granola" })
    .getByRole("button", { name: /^Favorite recipe/ })
  await expect(heart).toHaveAccessibleDescription("Granola")
  await expect(heart).toHaveAccessibleName("Favorite recipe, 2 favorites")
  await expect(heart).toHaveText("2")
  await heart.click()
  await expect(heart).toHaveAccessibleName("Favorite recipe, 3 favorites")
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await expect(heart).toHaveText("3")
  const card = page.getByRole("link", { name: "Granola" })
  const photo = await card.locator(".recipe-photo").boundingBox()
  const title = await card.getByRole("heading").boundingBox()
  if (!photo || !title) throw new Error("Missing recipe photo or title")
  expect(photo.width).toBeGreaterThan(140)
  expect(title.y).toBeGreaterThan(photo.y + photo.height)
  await card.click()
  await expect(page.locator(".recipe-heading .recipe-photo.no-photo")).toBeVisible()
  await page.getByRole("link", { name: "Back to popular recipes" }).click()
  await expect(page.getByText("2 of 2")).toBeVisible()
  await expect(card).toBeFocused()
})

test("a promotion across pages keeps the same heart available for undo until the next visit", async ({
  page,
}) => {
  await isolated(page)
  let saved = false
  let fail = true
  await page.route("**/public_recipes?*", (route) =>
    route.fulfill({
      json: {
        recipes: saved
          ? [{ id: 20, name: "Pumpkin soup", favorite_count: 2 }]
          : [{ id: 21, name: "Tomato soup", favorite_count: 2 }],
        pagination: { current_page: 2, total_pages: 2, total_entries: 21, per_page: 20 },
      },
    }),
  )
  await page.route("**/favorite_recipes/membership?*", (route) =>
    route.fulfill({ json: { memberships: saved ? { 21: 80 } : {} } }),
  )
  await page.route("**/favorite_recipes", (route) => {
    if (fail) {
      fail = false
      return route.fulfill({ status: 422, json: {} })
    }
    saved = true
    return route.fulfill({ status: 201, json: { favorite_recipe: { id: 80, recipe: { id: 21 } } } })
  })
  await page.route("**/favorite_recipes/80", (route) => {
    saved = false
    return route.fulfill({ status: 204 })
  })
  await page.goto("/recipes/popular?page=2")
  await register(page)
  const heart = page.getByRole("button", { name: /^Favorite recipe/, description: "Tomato soup" })
  await heart.click()
  await expect(page.getByRole("alert")).toBeVisible()
  await expect(heart).toHaveText("2")
  await expect(heart).toHaveAttribute("aria-pressed", "false")
  await heart.focus()
  await heart.press("Enter")
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await expect(heart).toHaveText("3")
  await expect(heart).toBeFocused()
  await heart.press("Enter")
  await expect(heart).toHaveAttribute("aria-pressed", "false")
  await expect(heart).toHaveText("2")
  await heart.click()
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await expect(page).toHaveURL(/page=2/)
  await page.reload()
  await expect(page.getByRole("link", { name: "Pumpkin soup" })).toBeVisible()
  await expect(heart).toHaveCount(0)
})

test("a popular recipe shows a count only while it has favorites", async ({ page }) => {
  await isolated(page)
  await page.goto("/recipes")
  const { nickname } = await register(page)
  const { user } = await (await page.request.get("/api/v1/session")).json()
  const name = "Soup " + nickname
  const created = await page.request.post("/api/v1/users/" + user.id + "/recipes", {
    headers: { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin },
    data: { name, visibility: "public" },
  })
  expect(created.ok()).toBe(true)
  await page.goto("/recipes/popular?search=" + nickname)
  const heart = page
    .getByRole("article")
    .filter({ hasText: name })
    .getByRole("button", { name: /^Favorite recipe/ })
  const expectEmpty = async () => {
    await expect(heart).toHaveAttribute("aria-pressed", "false")
    await expect(heart).toHaveAccessibleName("Favorite recipe")
    await expect(heart).toHaveText("")
    await expect(heart.locator("svg")).toHaveAttribute("fill", "none")
  }
  await expectEmpty()
  await heart.click()
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await expect(heart).toHaveAccessibleName("Favorite recipe, 1 favorite")
  await expect(heart).toHaveText("1")
  await heart.click()
  await expectEmpty()
})

test("popular filters combine text and ingredients and survive returning from a recipe", async ({
  page,
}) => {
  await isolated(page)
  const recipe = { id: 6, name: "Lunch", ingredients: [], total: {}, weight_grams: 0 }
  const queries: URLSearchParams[] = []
  await page.route("**/public_recipes?*", (route) => {
    queries.push(new URL(route.request().url()).searchParams)
    return route.fulfill({
      json: {
        recipes: [{ ...recipe, favorite_count: 0 }],
        pagination: { current_page: 1, total_pages: 1, total_entries: 1, per_page: 20 },
      },
    })
  })
  await page.route("**/public_recipes/6", (route) => route.fulfill({ json: { recipe } }))
  await page.route("**/favorite_recipes/membership?*", (route) =>
    route.fulfill({ json: { memberships: {}, favorite_id: null } }),
  )
  await page.goto("/recipes/popular?page=2")
  await register(page)
  const term = page.getByLabel("Name or description")
  await term.fill("Lunch")
  const add = page.getByRole("button", { name: "Must include…" })
  for (const label of ["Ruginė", "Avižiniai"]) {
    await add.click()
    await page.getByLabel("Search foods").fill(label)
    await page.getByRole("button", { name: new RegExp("^" + label) }).click()
    await expect(page.getByRole("button", { name: new RegExp("Remove " + label) })).toBeVisible()
  }
  await expect.poll(() => queries.at(-1)?.get("item_ids")?.split(",").length).toBe(2)
  expect(queries.at(-1)?.get("page")).toBe("1")
  expect(queries.at(-1)?.get("search")).toBe("Lunch")
  await page.getByRole("link", { name: "Lunch" }).click()
  await page.getByText("Back to popular recipes").click()
  await expect(term).toHaveValue("Lunch")
  await page.getByRole("button", { name: /Remove Ruginė/ }).click()
  await expect.poll(() => queries.at(-1)?.get("item_ids")?.split(",").length).toBe(1)
  await page.getByText("Clear filters").click()
  await expect(term).toHaveValue("")
  await expect(page).not.toHaveURL(/item_ids/)
})

test("popular nutrition limits validate ranges, exact matches and decimal commas", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/recipes/popular?search=toast&meal=lunch&log=1")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("Nutrients").click()
  await expect(page.getByLabel("Salt min (g)")).toHaveCount(0)
  await btn("More nutrients").click()
  await expect(page.getByLabel("Salt min (g)")).toBeVisible()
  await page.getByLabel("Protein min (g)").fill("50")
  await page.getByLabel("Protein max (g)").fill("49")
  await expect(btn("Apply limits")).toBeDisabled()
  await page.getByLabel("Protein max (g)").fill("50")
  await page.getByLabel("Energy max (kcal)").fill("650,5")
  const request = page.waitForRequest(
    (r) => r.url().includes("public_recipes?") && r.url().includes("min_protein"),
  )
  await btn("Apply limits").click()
  const query = new URL((await request).url()).searchParams
  expect(Object.fromEntries(query)).toMatchObject({
    min_protein: "50",
    max_protein: "50",
    max_calories: "650.5",
    search: "toast",
  })
  await expect(page.getByText("Per whole recipe", { exact: true })).toBeVisible()
  await btn("Remove Protein ≥ 50 g").click()
  await expect(page).not.toHaveURL(/min_protein/)
  await expect(page).toHaveURL(/max_protein/)
  await btn("Clear filters").click()
  await expect(page).not.toHaveURL(/max_protein/)
  await expect(page).toHaveURL(/meal=lunch/)
})
