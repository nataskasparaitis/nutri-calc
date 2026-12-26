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

test("recipe publishing is opt-in and failed changes preserve saved privacy", async ({ page }) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("New recipe").click()
  const visibility = page.getByLabel("Who can view this recipe?")
  await expect(visibility).toHaveValue("private")
  await page.getByLabel("Recipe name").fill("Fresh salad")
  await btn("Create recipe").click()
  await btn("Edit recipe").click()
  await visibility.selectOption("public")
  await btn("Save recipe").click()
  const link = page.getByLabel("Public link")
  await expect(link).toHaveValue(/\/public\/recipes\/\d+$/)
  await btn("Copy link").click()
  await expect(page.getByText(/Link copied|Select Copy to share/)).toBeVisible()
  await btn("Edit recipe").click()
  await visibility.selectOption("private")
  await expect(page.getByText(/in their favorites/)).toBeVisible()
  await page.route("**/recipes/*", (route) =>
    route.request().method() === "PATCH" ? route.fulfill({ status: 500 }) : route.continue(),
  )
  await btn("Save recipe").click()
  await expect(page.getByRole("alert")).toBeVisible()
  await btn("Close").click()
  await expect(link).toBeVisible()
  await page.unroute("**/recipes/*")
  await btn("Edit recipe").click()
  await expect(visibility).toHaveValue("public")
  await visibility.selectOption("private")
  await btn("Save recipe").click()
  await expect(page.getByText(/Private · Only you/)).toBeVisible()
  await expect(link).toHaveCount(0)
})

test("public favorites return after sign in, survive failed removal and disappear when private", async ({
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
    await page.request.post(url, { headers, data: { name: "Popular toast", visibility: "public" } })
  ).json()
  const guest = await browser.newPage({ viewport: page.viewportSize() })
  try {
    await isolated(guest)
    await guest.goto(new URL("/public/recipes/" + recipe.id, page.url()).href)
    await guest.getByText("Sign in to favorite").click()
    await register(guest)
    const btn = (name: string) => guest.getByRole("button", { name, exact: true })
    await btn("Favorite recipe").click()
    await expect(btn("Favorite recipe")).toHaveAttribute("aria-pressed", "true")
    await guest.getByText("Back to recipes").click()
    await btn("Favorites").click()
    await guest.getByRole("link", { name: "Popular toast" }).click()
    await guest.route("**/favorite_recipes/*", (route) =>
      route.request().method() === "DELETE" ? route.fulfill({ status: 500 }) : route.continue(),
    )
    await btn("Favorite recipe").click()
    await expect(guest.getByRole("alert")).toBeVisible()
    await expect(btn("Favorite recipe")).toHaveAttribute("aria-pressed", "true")
    await guest.unroute("**/favorite_recipes/*")
    await btn("Favorite recipe").click()
    await expect(btn("Favorite recipe")).toHaveAttribute("aria-pressed", "false")
    await btn("Favorite recipe").click()
    await expect(btn("Favorite recipe")).toHaveAttribute("aria-pressed", "true")
    await page.request.patch(url + "/" + recipe.id, { headers, data: { visibility: "private" } })
    await guest.reload()
    await expect(guest.getByText("Recipe unavailable")).toBeVisible()
  } finally {
    await guest.close()
  }
})
