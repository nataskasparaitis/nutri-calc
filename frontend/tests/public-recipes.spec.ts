import { test, expect } from "@playwright/test"
import { isolated, register } from "./helpers"
test("public recipe links show nutrition to guests and clear it after a privacy change", async ({
  page,
  browser,
}) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  const id = (await (await page.request.get("/api/v1/session")).json()).user.id
  const url = "/api/v1/users/" + id + "/recipes"
  const headers = { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin }
  const { recipe } = await (
    await page.request.post(url, {
      headers,
      data: {
        name: "Toast",
        visibility: "public",
        description: "Serve warm.",
        serving_name: "Slice",
        serving_grams: 40,
      },
    })
  ).json()
  const { items } = await (await page.request.get("/api/v1/items?search=Rugin")).json()
  expect(
    (
      await page.request.post(url + "/" + recipe.id + "/recipe_items", {
        headers,
        data: { item_id: items[0].id, grams: 100 },
      })
    ).ok(),
  ).toBe(true)
  const guest = await browser.newPage()
  try {
    await isolated(guest)
    await guest.goto(new URL("/public/recipes/" + recipe.id, page.url()).href)
    await expect(guest.getByText("Serve warm.")).toBeVisible()
    await expect(guest.getByText("1 Slice · 40 g")).toBeVisible()
    await expect(guest.getByText("220 kcal")).toBeVisible()
    await expect(guest.getByText("Edit recipe")).toHaveCount(0)
    expect(
      (
        await page.request.patch(url + "/" + recipe.id, {
          headers,
          data: { visibility: "private" },
        })
      ).ok(),
    ).toBe(true)
    await guest.reload()
    await expect(guest.getByText("Recipe unavailable")).toBeVisible()
    await expect(guest.getByText("Serve warm.")).toHaveCount(0)
  } finally {
    await guest.close()
  }
})
