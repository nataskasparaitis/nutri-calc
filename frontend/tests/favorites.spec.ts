import { test, expect } from "@playwright/test"
import { isolated, register, logout, bread, login } from "./helpers"
test("favorite foods stay personal across lists and reuse the portion editor", async ({ page }) => {
  await isolated(page)
  await page.goto("/foods?date=2026-03-16&meal=lunch")
  await register(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await expect(page.getByRole("heading", { name: "Add to Lunch" })).toBeVisible()
  const field = page.getByLabel("Search foods")
  const top = await field.evaluate((input) => input.getBoundingClientRect().top)
  await button("Favorites").click()
  await expect(field).toHaveAttribute("placeholder", "Search favorites")
  expect(await field.evaluate((input) => input.getBoundingClientRect().top)).toBe(top)
  await expect(page.getByText("No favorites yet")).toBeVisible()
  await button("Search all foods").click()
  await bread(page)
  await expect(page.getByRole("heading", { name: /Ruginė/ })).toBeVisible()
  const heart = page.getByRole("button", { name: /^Favorite food\b/ })
  await expect(heart).toBeEnabled()
  await heart.click()
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await button("Back to foods").click()
  await button("Favorites").click()
  await expect(heart).toHaveCount(1)
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await page.getByRole("button", { name: /Ruginė/ }).click()
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  await page.getByLabel("Weight (g)", { exact: true }).fill("40")
  await button("Save to diary").click()
  await expect(page.getByRole("link", { name: /Ruginė/ })).toBeVisible()
  await expect(page).toHaveURL(/date=2026-03-16/)
  await page.getByRole("link", { name: "Foods", exact: true }).click()
  for (const list of ["Recent", "Frequent"]) {
    await button(list).click()
    await expect(heart).toHaveCount(1)
    await expect(heart).toHaveAttribute("aria-pressed", "true")
  }
  await page.route("**/favorite_items/*", (route) =>
    route.request().method() === "DELETE" ? route.fulfill({ status: 500 }) : route.continue(),
  )
  await heart.click()
  await expect(page.getByRole("alert")).toBeVisible()
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await page.unroute("**/favorite_items/*")
  await logout(page)
  await page.goto("/foods?view=favorites")
  await register(page)
  await expect(page.getByText("No favorites yet")).toBeVisible()
})
test("favorite foods beyond page one use membership IDs for removal", async ({ page }) => {
  await isolated(page)
  await page.goto("/foods")
  await register(page)
  const id = (await (await page.request.get("/api/v1/session")).json()).user.id
  const url = "/api/v1/users/" + id + "/favorite_items"
  // Other browser workers can promote a food while this test is running.
  const result = await page.request.get("/api/v1/items?search=Test+food&per_page=30")
  const items = (await result.json()).items.filter((food: { name: string }) =>
    /^Test food 0(?:[01]\d|20)$/.test(food.name),
  )
  expect(items).toHaveLength(21)
  for (const food of items)
    expect(
      (
        await page.request.post(url, {
          headers: { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin },
          data: { item_id: food.id },
        })
      ).ok(),
    ).toBe(true)
  const filters = "/foods?view=favorites&meal=lunch&date=2026-03-16&search=Test+food"
  await page.goto(filters + "&page=2")
  const heart = page.getByRole("button", { name: /^Favorite food\b/ })
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  const choices = page.getByRole("complementary", { name: "Categories" }).locator("option")
  const expected = new Set(items.map((item: { category: string }) => item.category))
  await expect(choices).toHaveCount(expected.size + 1)
  expect(
    new Set(
      await choices.evaluateAll((options) => options.map((node) => node.getAttribute("value"))),
    ),
  ).toEqual(new Set(["", ...expected]))
  const removed = await heart.getAttribute("aria-description")
  const food = items.find((item: { name: string }) => item.name === removed)
  await page.route("**/favorite_items/*", (route) => route.fulfill({ status: 422, json: {} }), {
    times: 1,
  })
  await heart.click()
  await expect(page.getByRole("alert")).toBeVisible()
  await expect(page).toHaveURL(filters + "&page=2")
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await heart.click()
  await expect(page).toHaveURL(filters)
  await expect(heart).toHaveCount(20)
  await expect(page.getByLabel("Search foods")).toHaveValue("Test food")
  await page.goto(filters + "&page=2")
  await expect(page.getByText("Page unavailable")).toBeVisible()
  await page.goto("/foods/" + food.id)
  await expect(heart).toHaveAttribute("aria-pressed", "false")
})

test("removing the last match on a second picker page keeps the ingredient search open", async ({
  page,
}) => {
  await isolated(page)
  let removed = false
  await page.route("**/favorite_items?*", (route) => {
    const current = Number(new URL(route.request().url()).searchParams.get("page"))
    const items = Array.from({ length: removed ? 20 : 21 }, (_, n) => ({
      id: 101 + n,
      item: { id: n + 1, name: "Oats " + (n + 1) },
    }))
    return route.fulfill({
      json: {
        favorite_items: items.slice((current - 1) * 20, current * 20),
        pagination: {
          current_page: current,
          total_entries: items.length,
          per_page: 20,
          total_pages: removed ? 1 : 2,
        },
      },
    })
  })
  await page.route("**/favorite_items/121", (route) => {
    removed = true
    return route.fulfill({ status: 204 })
  })
  await page.goto("/recipes")
  await register(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await button("New recipe").click()
  await page.getByLabel("Recipe name").fill("Breakfast")
  await button("Create recipe").click()
  await button("Add ingredient").click()
  const modal = page.getByRole("dialog")
  await modal.getByRole("button", { name: "Favorites" }).click()
  await modal.getByLabel("Search foods").fill("oats")
  await modal.getByRole("button", { name: "Next" }).click()
  const hearts = modal.getByRole("button", { name: /^Favorite food/ })
  await expect(hearts).toHaveCount(1)
  await hearts.click()
  await expect(hearts).toHaveCount(20)
  await expect(modal.getByLabel("Search foods")).toHaveValue("oats")
  await expect(page).not.toHaveURL(/search|page=/)
})

test("counts change in place and the next visit uses the new popularity order", async ({
  page,
}, info) => {
  await isolated(page)
  const name = "ZZZ ingredient " + (info.project.name === "desktop" ? 1 : 2)
  const url = "/foods?search=ZZZ+ingredient"
  await page.goto(url)
  const account = await register(page)
  const hearts = page.getByRole("button", {
    name: /^Favorite food\b/,
    description: new RegExp("^(ZZZ ingredient 0|" + name + ")$"),
  })
  const heart = page.getByRole("button", { name: /^Favorite food\b/, description: name })
  await expect(heart).toBeEnabled()
  await expect(heart).toHaveText("")
  await expect(heart.locator("svg")).toHaveAttribute("fill", "none")
  await expect(hearts.first()).toHaveAttribute("aria-description", "ZZZ ingredient 0")
  await heart.click()
  await expect(heart).toHaveAccessibleName("Favorite food, 1 favorite")
  await expect(heart).toHaveText("1")
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await expect(hearts.first()).toHaveAttribute("aria-description", "ZZZ ingredient 0")
  await page.reload()
  await expect(hearts.first()).toHaveAttribute("aria-description", name)
  await logout(page)

  await page.goto(url)
  await register(page)
  await expect(heart).toHaveAttribute("aria-pressed", "false")
  await expect(heart).toHaveText("1")
  await expect(heart.locator("svg")).toHaveAttribute("fill", "none")
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await expect(page.getByRole("heading", { name, exact: true })).toBeVisible()
  const detail = page.getByRole("button", { name: /^Favorite food\b/ })
  await expect(detail).toHaveText("1")
  await detail.click()
  await expect(detail).toHaveAccessibleName("Favorite food, 2 favorites")
  await expect(detail).toHaveAttribute("aria-pressed", "true")
  await detail.click()
  await expect(detail).toHaveText("1")
  await expect(detail).toHaveAttribute("aria-pressed", "false")
  await logout(page)

  await page.goto(url)
  await login(page, account)
  await heart.click()
  await expect(heart).toHaveAttribute("aria-pressed", "false")
  await expect(heart).toHaveText("")
  await expect(hearts.first()).toHaveAttribute("aria-description", name)
  await page.reload()
  await expect(hearts.first()).toHaveAttribute("aria-description", "ZZZ ingredient 0")
})

test("a heart on page three stays under the cursor for an immediate undo", async ({
  page,
}, info) => {
  await isolated(page)
  await page.goto("/foods?search=Test+food&page=3&meal=lunch")
  await register(page)
  const hearts = page.getByRole("button", { name: /^Favorite food\b/ })
  await expect(hearts).toHaveCount(20)
  const card = hearts.nth(info.project.name === "desktop" ? 3 : 7)
  await expect(card).toBeEnabled()
  await card.scrollIntoViewIfNeeded()
  const original = page.url()
  const order = () =>
    hearts.evaluateAll((nodes) => nodes.map((node) => node.getAttribute("aria-description")))
  const names = await order()
  const position = () =>
    card.evaluate((node) => node.closest(".food-card")!.getBoundingClientRect().top)
  const top = await position()
  const reads: string[] = []
  page.on("request", (r) => {
    if (new URL(r.url()).pathname === "/api/v1/items") reads.push(r.url())
  })
  await card.click()
  await expect(card).toHaveAttribute("aria-pressed", "true")
  await expect(card).toHaveText("1")
  await expect(card).toBeEnabled()
  expect(await order()).toEqual(names)
  expect(await position()).toBeCloseTo(top, 0)
  await page.evaluate(() => window.dispatchEvent(new Event("visibilitychange")))
  await card.click()
  await expect(card).toHaveAttribute("aria-pressed", "false")
  await expect(card).toHaveText("")
  await expect(card).toBeEnabled()
  expect(await order()).toEqual(names)
  expect(page.url()).toBe(original)
  expect(reads).toEqual([])
  await page.getByRole("button", { name: "Favorites", exact: true }).click()
  await expect(page.getByText("No favorites yet")).toBeVisible()
})
