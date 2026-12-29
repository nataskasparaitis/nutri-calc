import { test, expect } from "@playwright/test"
import { isolated, register, logout, bread } from "./helpers"
test("recipe library keeps copies private, saves favorites and retires only the chosen recipe", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  const title = (name: string) => page.getByRole("heading", { name, exact: true })
  const name = page.getByLabel("Recipe name")
  await btn("New recipe").click()
  await name.fill("Soup")
  await btn("Create recipe").click()
  await expect(title("Soup")).toBeVisible()
  const original = page.url()
  await btn("Favorite recipe").click()
  await expect(btn("Favorite recipe")).toHaveAttribute("aria-pressed", "true")
  await btn("Duplicate").click()
  await name.fill("Soup")
  await expect(btn("Create copy")).toBeDisabled()
  await name.fill("Broth")
  await btn("Create copy").click()
  await expect(title("Broth")).toBeVisible()
  await btn("Edit recipe").click()
  await name.fill("Soup")
  await btn("Save recipe").click()
  await expect(page.getByRole("alert")).toBeVisible()
  await name.fill("Stock")
  await btn("Save recipe").click()
  await expect(title("Stock")).toBeVisible()
  await btn("Retire").click()
  await btn("Retire recipe").click()
  await btn("Favorites").click()
  await page.getByRole("link", { name: "Soup", exact: true }).click()
  // The gallery also has a heart. Wait for the recipe's own controls.
  await expect(page.getByRole("link", { name: "Back to recipes" })).toBeVisible()
  await expect(btn("Favorite recipe")).toHaveAttribute("aria-pressed", "true")
  await btn("Favorite recipe").click()
  await expect(btn("Favorite recipe")).toHaveAttribute("aria-pressed", "false")
  await page.getByText("Back to recipes").click()
  await expect(title("No favorite recipes yet")).toBeVisible()
  await logout(page)
  await page.goto(original)
  await register(page)
  await expect(title("Recipe unavailable")).toBeVisible()
  await expect(btn("Edit recipe")).toHaveCount(0)
})

test("recipe library opens a saved recipe from someone else read only", async ({ page }) => {
  await isolated(page)
  const recipe = { id: 100000, name: "Porridge", user_id: 999999 }
  await page.route("**/favorite_recipes?*", (route) =>
    route.fulfill({
      json: {
        favorite_recipes: [{ id: 7, recipe }],
        pagination: { current_page: 1, total_pages: 1, total_entries: 1, per_page: 20 },
      },
    }),
  )
  await page.route("**/public_recipes/100000", (route) =>
    route.fulfill({
      json: {
        recipe: {
          ...recipe,
          ingredients: [{ item_id: 1, name: "Oats", grams: 50 }],
          total: {},
          weight_grams: 50,
        },
      },
    }),
  )
  await page.route("**/favorite_recipes/membership?*", (route) =>
    route.fulfill({ json: { favorite_id: 7 } }),
  )
  await page.goto("/recipes?view=favorites&log=1&meal=lunch&date=2026-03-16")
  await register(page)
  await page.getByRole("link", { name: "Porridge" }).click()
  await expect(page.getByRole("button", { name: "Favorite recipe" })).toHaveAttribute(
    "aria-pressed",
    "true",
  )
  await page.route("**/recipes/100000/duplicate", (route) =>
    route.fulfill({ json: { recipe: { id: 12345 } } }),
  )
  await page.getByText("Copy privately and log").click()
  await page.getByText("Continue to portion").click()
  await expect(page).toHaveURL(/\/recipes\/12345\?date=2026-03-16&meal=lunch&log=1$/)
  await expect(page.getByRole("button", { name: "Edit recipe" })).toHaveCount(0)
})

test("recipe description accepts multiline plain text and can be cleared", async ({ page }) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  await page.getByText("New recipe").click()
  await page.getByLabel("Recipe name").fill("Soup")
  const description = page.getByLabel("Description (optional)")
  const text = "Mix ingredients.\n<strong>Serve warm.</strong>"
  await description.fill(text)
  await page.getByText("Create recipe").click()
  const note = page.locator(".recipe-description")
  await expect(note).toHaveText(text)
  await page.reload()
  await expect(note).toHaveText(text)
  await expect(note.locator("strong")).toHaveCount(0)
  await page.getByText("Edit recipe").click()
  await description.clear()
  await page.getByText("Save recipe").click()
  await expect(page.getByRole("dialog")).toHaveCount(0)
  await expect(note).toHaveCount(0)
  await page.reload()
  await expect(page.getByText("Edit recipe")).toBeVisible()
  await expect(note).toHaveCount(0)
})

test("a second account logs a private copy without changing the public recipe", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("New recipe").click()
  await page.getByLabel("Recipe name").fill("Shared toast")
  await page.getByLabel("Who can view this recipe?").selectOption("public")
  await btn("Create recipe").click()
  await btn("Add ingredient").click()
  await bread(page)
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  await page.getByLabel("Ingredient weight (g)").fill("100")
  await btn("Save ingredient").click()
  await expect(page.getByRole("button", { name: /Edit Ruginė/ })).toBeVisible()
  const shared = await page.getByLabel("Public link").inputValue()
  await logout(page)
  await page.goto(shared)
  await page.getByRole("link", { name: /Ruginė/ }).click()
  await expect(page.getByRole("heading", { name: "Nutrition per 100 g" })).toBeVisible()
  await expect(btn("Log food")).toHaveCount(0)
  await btn("Back to recipe").click()
  await expect(page).toHaveURL(shared)
  await page.goto("/")
  await register(page)
  await page.goto(shared + "?date=2026-03-16&meal=lunch&log=1")
  await expect(btn("Edit recipe")).toHaveCount(0)
  await btn("Copy privately and log").click()
  await page.getByLabel("Recipe name").fill("My toast")
  await btn("Continue to portion").click()
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  await expect(page.getByLabel("Date", { exact: true })).toHaveValue("2026-03-16")
  const copy = new URL(page.url()).pathname
  await btn("Log recipe").click()
  await expect(page).toHaveURL(/\/\?date=2026-03-16$/)
  const lunch = page.locator(".meal").filter({ hasText: "Lunch" })
  await expect(lunch.getByRole("link", { name: /My toast/ })).toContainText("220 kcal")
  await page.goto(copy)
  await expect(page.getByText(/Private · Only you/)).toBeVisible()
  await page.goto(shared)
  await expect(page.getByRole("heading", { name: "Shared toast" })).toBeVisible()
  await expect(btn("Edit recipe")).toHaveCount(0)
})

test("personal recipe cards save and remove without opening details", async ({ page }) => {
  await isolated(page)
  await page.goto("/recipes")
  await register(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await button("New recipe").click()
  await page.getByLabel("Recipe name").fill("Blueberry muffins")
  await page.getByLabel("Category (optional)").selectOption("baking")
  await button("Create recipe").click()
  await page.getByText("Back to recipes").click()
  // The outgoing detail page also has a heart with the same accessible name.
  const heart = page
    .getByRole("article")
    .getByRole("button", { name: "Favorite recipe", exact: true })
  await expect(heart).toHaveAccessibleDescription("Blueberry muffins")
  await expect(heart).toHaveAttribute("aria-pressed", "false")
  await expect(heart).toBeEnabled()
  if ((page.viewportSize()?.width ?? 0) < 960) await heart.tap()
  else await heart.press("Space")
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  await expect(page).toHaveURL(/\/recipes$/)
  await button("Favorites").click()
  // The card and category also exist in My collection while navigation settles.
  await expect(button("Favorites")).toHaveAttribute("aria-pressed", "true")
  await expect(heart).toHaveAttribute("aria-pressed", "true")
  const categories = page.getByRole("complementary", { name: "Categories" })
  await expect(categories.locator("option")).toHaveText(["Everything", "Baking"])
  if ((page.viewportSize()?.width ?? 0) < 960)
    await categories.getByRole("combobox").selectOption("baking")
  else await button("Baking").click()
  await expect(page).toHaveURL(/view=favorites&category=baking/)
  if ((page.viewportSize()?.width ?? 0) < 960)
    await expect(categories.getByRole("combobox")).toHaveValue("baking")
  else await expect(button("Baking")).toHaveAttribute("aria-pressed", "true")
  await heart.click()
  await expect(page.getByText("No favorite recipes yet")).toBeVisible()
  await expect(page).not.toHaveURL(/category=/)
  await button("My collection").click()
  await expect(heart).toHaveAttribute("aria-pressed", "false")
})
