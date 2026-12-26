import { test, expect } from "@playwright/test"
import { isolated, register, logout, bread } from "./helpers"
test("favorite foods stay personal across lists and reuse the portion editor", async ({ page }) => {
  await isolated(page)
  await page.goto("/foods?date=2026-03-16&meal=lunch")
  await register(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await expect(page.getByRole("heading", { name: "Add to Lunch" })).toBeVisible()
  const field = page.getByLabel("Search foods")
  const top = await field.evaluate((input) => input.getBoundingClientRect().top)
  await button("Favorites").click()
  await expect(field).toHaveAttribute("placeholder", "Search all foods")
  expect(await field.evaluate((input) => input.getBoundingClientRect().top)).toBe(top)
  await expect(page.getByText("No favorites yet")).toBeVisible()
  await button("Search all foods").click()
  await bread(page)
  await expect(page.getByRole("heading", { name: /Ruginė/ })).toBeVisible()
  const heart = button("Favorite food")
  await expect(heart).toBeEnabled()
  await heart.click()
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await button("Back to foods").click()
  await button("Favorites").click()
  await expect(heart).toHaveCount(1)
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await page.getByRole("button", { name: /Ruginė/ }).click()
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  await button("Log food").click()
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
  const { items } = await (await page.request.get("/api/v1/items?per_page=21")).json()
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
  await page.goto("/foods?view=favorites&page=2")
  const heart = page.getByRole("button", { name: "Favorite food", exact: true })
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  const choices = page.getByRole("complementary", { name: "Categories" }).locator("option")
  const expected = new Set(items.map((item: { category: string }) => item.category))
  await expect(choices).toHaveCount(expected.size + 1)
  expect(
    new Set(
      await choices.evaluateAll((options) => options.map((node) => node.getAttribute("value"))),
    ),
  ).toEqual(new Set(["", ...expected]))
  await heart.click()
  await expect(page.getByText("Page unavailable")).toBeVisible()
  await page.getByRole("button", { name: "Previous" }).click()
  await expect(heart).toHaveCount(20)
  await page.goto("/foods/" + items[0].id)
  await expect(heart).toHaveAttribute("aria-pressed", "false")
})
