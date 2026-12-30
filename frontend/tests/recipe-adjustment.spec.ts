import { test, expect } from "@playwright/test"
import { isolated, register, bread } from "./helpers"

test("adjust ingredients during logging and after a reload without changing the saved recipe", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/recipes?meal=lunch&date=2026-03-16")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("New recipe").click()
  await page.getByLabel("Recipe name").fill("Oats and bread")
  await btn("Create recipe").click()
  await btn("Add ingredient").click()
  await bread(page)
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  const weight = page.getByLabel("Ingredient weight (g)")
  await weight.fill("200")
  await btn("Save ingredient").click()
  await expect(page.getByText("440 kcal", { exact: true })).toBeVisible()
  await btn("Add ingredient").click()
  await page.getByLabel("Search foods").fill("Avižiniai dribsniai")
  await page.getByRole("button", { name: /Avižiniai dribsniai/ }).click()
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  await weight.fill("80")
  await btn("Save ingredient").click()
  await expect(page.getByText("720 kcal", { exact: true })).toBeVisible()
  const recipe = page.url()
  await page.getByRole("link", { name: "Log portion" }).click()
  const grams = page.getByLabel("Portion (g)", { exact: true })
  await expect(grams).toHaveValue("100")
  await expect(btn("Whole batch, 280 g")).toHaveAttribute("aria-pressed", "false")
  await btn("Whole batch, 280 g").click()
  await expect(grams).toHaveValue("280")
  await btn("Whole batch, 280 g").click()
  await expect(grams).toHaveValue("100")
  await btn("Half batch, 140 g").click()
  await expect(page.getByText("360 kcal", { exact: true })).toBeVisible()
  await btn("Adjust ingredients").click()
  const measure = page.getByRole("radiogroup", { name: /Measure for Ruginė duona/ })
  await measure.getByRole("radio", { name: "Slice" }).click()
  await expect(page.getByLabel(/Number of servings for Ruginė duona/)).toHaveValue("5")
  await page.getByLabel(/Choose serving count for Ruginė duona/).selectOption("3")
  await expect(grams).toHaveValue("100")
  await expect(page.getByText("272 kcal", { exact: true })).toBeVisible()
  await btn("Reset").click()
  await expect(measure.getByRole("radio", { name: "Grams" })).toBeChecked()
  const oats = page.getByLabel("Avižiniai dribsniai (g)")
  await oats.fill("60")
  await expect(grams).toHaveValue("130")
  await expect(page.getByText("325 kcal", { exact: true })).toBeVisible()
  await oats.fill("-1")
  await expect(btn("Log recipe")).toBeDisabled()
  await btn("Reset").click()
  await expect(oats).toHaveValue("80")
  await expect(grams).toHaveValue("140")
  await btn("Whole batch, 280 g").click()
  await oats.fill("60")
  await expect(page.getByLabel("Portion (g)", { exact: true })).toHaveValue("260")
  await expect(page.getByText("650 kcal", { exact: true })).toBeVisible()
  await expect(btn("Estimate cost")).toBeEnabled()
  await btn("Log recipe").click()
  const diary = page.getByRole("link", { name: /Oats and bread/ })
  await expect(diary).toContainText("650 kcal")
  await expect(diary).toContainText("Whole batch · 260 g")
  const dinner = page.locator('[data-meal="dinner"]')
  await diary.dragTo(dinner)
  await expect(dinner.locator("a.log")).toContainText("Whole batch · 260 g")
  await expect(dinner.locator("a.log")).toContainText("650 kcal")
  await page.getByRole("button", { name: "Undo", exact: true }).click()
  await expect(page.locator('[data-meal="lunch"] a.log')).toContainText("650 kcal")
  await diary.click()
  await expect(page.getByRole("heading", { name: "Oats and bread" })).toBeVisible()
  await page.getByRole("link", { name: "Back to diary" }).click()
  await page.getByRole("link", { name: "Edit portion" }).press("Enter")
  await page.route("**/api/v1/stores", (r) =>
    r.fulfill({
      json: { stores: [{ id: 1, source: "rimi", retailer: "Rimi", area: "", channel: "online" }] },
    }),
  )
  await page.route("**/recipes/*/cost?*", (r) =>
    r.fulfill({
      json: {
        complete: false,
        subtotal_cents: 0,
        missing_item_ids: [],
        ingredients: [],
        portion_costs: {},
      },
    }),
  )
  await page.reload()
  const request = () =>
    page.waitForRequest((r) => r.method() === "POST" && r.url().includes("/cost?"))
  const original = request()
  await btn("Estimate cost").click()
  const saved = (await original).postDataJSON()
  expect(saved.food_log_entry_id).toBe(Number(new URL(page.url()).pathname.split("/").pop()))
  expect(Object.values(saved.ingredient_grams)).toEqual(expect.arrayContaining([200, 60]))
  await expect(page.getByText(/Incomplete subtotal/)).toBeVisible()
  await btn("Adjust ingredients").click()
  await expect(oats).toHaveValue("60")
  const refresh = request()
  await oats.fill("0")
  const draft = (await refresh).postDataJSON()
  expect(draft.food_log_entry_id).toEqual(saved.food_log_entry_id)
  expect(Object.values(draft.ingredient_grams)).toEqual(expect.arrayContaining([200, 0]))
  await expect(page.getByText("440 kcal", { exact: true })).toBeVisible()
  const portion = page.getByLabel("Portion (g)", { exact: true })
  await portion.fill("100")
  await oats.fill("50")
  await expect(portion).toHaveValue("100")
  await expect(page.getByText("246 kcal", { exact: true })).toBeVisible()
  await btn("Save changes").click()
  await expect(diary).toContainText("246 kcal")
  await page.goto(recipe)
  await expect(page.getByText("720 kcal", { exact: true })).toBeVisible()
  await page.getByRole("link", { name: "Log portion" }).click()
  await btn("Adjust ingredients").click()
  await expect(oats).toHaveValue("80")
  await expect(btn("Estimate cost")).toBeVisible()
})

test("add and remove extra slices for a single log without changing the saved recipe", async ({
  page,
}) => {
  await isolated(page)
  await page.setViewportSize({ width: 320, height: 740 })
  await page.goto("/recipes?meal=lunch&date=2026-12-30")
  await register(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await button("New recipe").click()
  await page.getByLabel("Recipe name").fill("Breakfast oats")
  await button("Create recipe").click()
  await button("Add ingredient").click()
  const search = page.getByLabel("Search foods")
  await search.fill("Avižiniai dribsniai")
  await page.getByRole("button", { name: /Avižiniai dribsniai/ }).click()
  await button("Add ingredient").click()
  await button("Save ingredient").click()
  await expect(page.locator(".recipe-ingredient")).toContainText("100 g")
  const recipe = page.url()
  await page.getByRole("link", { name: "Log portion" }).click()
  await button("Whole batch, 100 g").click()
  await button("Adjust ingredients").click()
  await button("Add ingredient").click()
  await search.fill("Avižiniai dribsniai")
  await expect(
    page.getByRole("button", { name: /Avižiniai dribsniai.*Already in this batch/ }),
  ).toBeDisabled()
  await bread(page)
  await page.getByRole("dialog").getByRole("radio", { name: "Slice" }).click()
  await page.getByLabel("Choose serving count").selectOption("2")
  await button("Add to this log").click()
  await expect(page.getByText("2 × 40 g = 80 g")).toBeVisible()
  await expect(page.getByText("526 kcal", { exact: true })).toBeVisible()
  const count = page.getByLabel(/Choose serving count for Ruginė/)
  await count.selectOption("1")
  await expect(page.getByLabel("Portion (g)", { exact: true })).toHaveValue("140")
  await expect(page.getByText("438 kcal", { exact: true })).toBeVisible()
  await expect(page.getByText("Only in this log")).toBeVisible()
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
  await button("Log recipe").click()
  const row = page.locator("a.log")
  await expect(row).toContainText("438 kcal")
  await page.reload()
  const edit = page.getByRole("link", { name: "Edit portion" })
  await edit.press("Enter")
  await button("Adjust ingredients").click()
  await expect(count).toHaveValue("1")
  await page.getByRole("button", { name: /Remove Ruginė.* from this log/ }).click()
  await expect(page.getByText("350 kcal", { exact: true })).toBeVisible()
  await button("Save changes").click()
  await expect(row).toContainText("350 kcal")
  await edit.press("Enter")
  await button("Adjust ingredients").click()
  await expect(page.getByText("Only in this log")).toHaveCount(0)
  await page.goto(recipe)
  await expect(page.locator(".recipe-ingredient")).toHaveCount(1)
  await expect(page.locator(".recipe-ingredient")).toContainText("Avižiniai")
})

test("short units stay visible and long measures remain selectable at 320 px", async ({ page }) => {
  await isolated(page)
  await page.setViewportSize({ width: 320, height: 740 })
  const label = { calories: 100, protein: 1, fat: 1, carbohydrate: 20, salt: 0 }
  const long = "Large heaped tablespoon"
  const line = { grams: 100, per_100g: label }
  await page.route("**/recipes/77", (route) =>
    route.fulfill({
      json: {
        recipe: {
          id: 77,
          user_id: Number(route.request().url().split("/users/")[1]!.split("/")[0]),
          name: "Lunch",
          visibility: "private",
          ingredient_image_urls: [],
        },
      },
    }),
  )
  await page.route("**/recipes/77/nutrition", (route) =>
    route.fulfill({
      json: {
        weight_grams: 200,
        total: { ...label, calories: 200 },
        per_100g: label,
        batch: {
          version: "sample",
          cooked_weight_grams: null,
          ingredients: [
            {
              ...line,
              item_id: 1,
              name: "Tomatoes",
              serving_sizes: [
                { name: "Tomato", grams: 100 },
                { name: "Slice", grams: 25 },
              ],
            },
            { ...line, item_id: 2, name: "Dressing", serving_sizes: [{ name: long, grams: 30 }] },
          ],
        },
      },
    }),
  )
  await page.goto("/recipes/77?log=1")
  await register(page)
  const toggle = page.getByRole("button", { name: "Adjust ingredients" })
  await toggle.click()
  expect(
    await toggle.evaluate(
      (el) => el.getBoundingClientRect().width === el.parentElement!.getBoundingClientRect().width,
    ),
  ).toBe(true)
  const units = page.getByRole("radiogroup", { name: "Measure for Tomatoes" })
  await expect(units.getByRole("radio")).toHaveCount(3)
  const slice = units.getByRole("radio", { name: "Slice" })
  const targets = await units
    .getByRole("radio")
    .evaluateAll((buttons) =>
      buttons
        .map((button) => button.getBoundingClientRect())
        .every(({ width, height }) => width >= 44 && height >= 44),
    )
  expect(targets).toBe(true)
  await slice.click()
  await expect(page.getByLabel("Number of servings for Tomatoes")).toHaveValue("4")
  await units.getByRole("radio", { name: "Tomato" }).click()
  await expect(page.getByLabel("Number of servings for Tomatoes")).toHaveValue("1")
  const dressing = page.getByLabel("Dressing (g)")
  await dressing.fill("80")
  const unit = page.getByRole("combobox", { name: "Measure for Dressing" })
  await unit.selectOption(long)
  await expect(page.getByLabel("Number of servings for Dressing")).toHaveValue("")
  await expect(page.getByRole("button", { name: "Log recipe" })).toBeDisabled()
  await expect(page.getByText("1 × " + long + " = 30 g")).toBeVisible()
  await unit.selectOption({ label: "Grams" })
  await expect(dressing).toHaveValue("80")
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})

test("a long ingredient with no label still allows a fractional diary entry", async ({ page }) => {
  await isolated(page)
  await page.setViewportSize({ width: 320, height: 700 })
  await page.goto("/recipes?meal=dinner")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("New recipe").click()
  await page.getByLabel("Recipe name").fill("Chocolate toast")
  await btn("Create recipe").click()
  await btn("Add ingredient").click()
  await bread(page)
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  const weight = page.getByLabel("Ingredient weight (g)")
  await weight.fill("200")
  await btn("Save ingredient").click()
  await expect(page.getByText("440 kcal", { exact: true })).toBeVisible()
  await btn("Add ingredient").click()
  await page.getByLabel("Search foods").fill("Šokoladas")
  await page.getByRole("button", { name: /Šokoladas/ }).click()
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  await weight.fill("40")
  await btn("Save ingredient").click()
  const edit = page.getByRole("button", { name: /Edit Šokoladas/ })
  await expect(edit).toBeVisible()
  await expect(edit).toHaveCSS("width", "44px")
  await expect(edit.locator("svg")).toHaveCount(1)

  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
  await page.getByRole("link", { name: "Log portion" }).click()
  const warning = page.getByText("Nutrition is unknown", { exact: true })
  await warning.click()
  await expect(page.getByRole("listitem").filter({ hasText: /Šokoladas.*Energy/ })).toBeVisible()
  await btn("Quarter batch, 60 g").click()
  await btn("Adjust ingredients").click()
  await page.getByLabel(/Šokoladas.*\(g\)/).fill("0")
  await expect(warning).toHaveCount(0)
  await expect(page.getByText("110 kcal", { exact: true })).toBeVisible()
  await btn("Reset").click()
  await expect(warning).toBeVisible()
  await btn("Log recipe").click()
  const log = page.getByRole("link", { name: /Chocolate toast/ })
  await expect(log).toContainText("¼ batch · 60 g")
  await expect(log).toContainText("Unknown")
  await page.getByRole("link", { name: "Edit portion" }).press("Enter")
  await expect(page.getByLabel("Portion (g)", { exact: true })).toHaveValue("60")
  await btn("Half batch, 120 g").click()
  await btn("Save changes").click()
  await expect(log).toContainText("½ batch · 120 g")
})
