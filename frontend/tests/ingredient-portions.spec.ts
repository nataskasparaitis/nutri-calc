import { test, expect, type Page } from "@playwright/test"
import { isolated, login, logout, register, bread, oats } from "./helpers"

async function createRecipe(page: Page) {
  await page.goto("/recipes")
  await register(page)
  await page.getByRole("button", { name: "New recipe" }).click()
  await page.getByLabel("Recipe name").fill("Toast")
  await page.getByRole("button", { name: "Create recipe" }).click()
  await page.getByRole("button", { name: "Add ingredient" }).click()
}

async function addFood(page: Page, name: string, label: Record<string, number | string>) {
  await isolated(page)
  await page.goto("/foods")
  await login(page)
  const created = await page.request.post("/api/v1/items", {
    headers: { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin },
    data: { name, ...label },
  })
  expect(created.ok()).toBe(true)
  const { item } = await created.json()
  await logout(page)
  return item.id as number
}

test("switch between 100 g and four slices without changing the amount", async ({ page }, info) => {
  const name = "Sandwich bread " + info.project.name
  await addFood(page, name, {
    package_weight_grams: 500,
    serving_name: "Slice",
    serving_grams: 25,
    calories_per_100g: 200,
  })
  await createRecipe(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  const edit = () => button("Edit " + name).press("Enter")
  const line = page.locator(".recipe-ingredient")
  const measure = page.getByLabel("Measure", { exact: true })
  const save = button("Save ingredient")
  const calories = page.getByText("200 kcal", { exact: true })
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await button("Add ingredient").click()
  await save.click()
  await expect(line).toContainText("100 g")
  // The whole recipe and the per-100 g panel should agree.
  await expect(calories).toHaveCount(2)

  const writes: unknown[] = []
  page.on("request", (request) => {
    if (request.method() === "PATCH" && request.url().includes("/recipe_items/"))
      writes.push(request.postDataJSON())
  })
  await edit()
  await expect(page.getByText("Already saved as 100 g.")).toBeVisible()
  await measure.selectOption({ label: "Slice" })
  await expect(page.getByLabel("Number of servings")).toHaveValue("4")
  await expect(page.getByRole("dialog")).toContainText("4 × 25 g = 100 g")
  await save.click()
  await expect(line).toContainText("4 × Slice · 100 g")
  await page.reload()
  await expect(line).toContainText("4 × Slice · 100 g")
  await expect(calories).toHaveCount(2)
  await edit()
  await expect(measure.locator("option:checked")).toHaveText("Slice")
  await expect(page.getByLabel("Number of servings")).toHaveValue("4")
  await page.getByLabel("Choose serving count").selectOption("3")
  await expect(save).toBeEnabled()
  await page.getByLabel("Choose serving count").selectOption("4")
  await button("Done").click()
  await expect(page.getByRole("dialog")).toHaveCount(0)
  await edit()
  await measure.selectOption("grams")
  await expect(page.getByLabel("Ingredient weight (g)")).toHaveValue("100")
  await save.click()
  await expect(line).not.toContainText("Slice")
  await expect(line).toContainText("100 g")
  expect(writes).toEqual([
    { servings: 4, serving_name: "Slice", serving_grams: 25 },
    { grams: 100 },
  ])
})

test("adjust slices for one log and reopen the saved count in the diary", async ({
  page,
}, info) => {
  const name = "Toast slices " + info.project.name
  await addFood(page, name, {
    package_weight_grams: 500,
    serving_name: "Slice",
    serving_grams: 25,
    calories_per_100g: 200,
  })
  await createRecipe(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await button("Add ingredient").click()
  await page.getByLabel("Measure", { exact: true }).selectOption({ label: "Slice" })
  await page.getByLabel("Choose serving count").selectOption("4")
  await button("Save ingredient").click()
  await expect(page.locator(".recipe-ingredient")).toContainText("4 × Slice · 100 g")
  const recipe = page.url()
  await page.getByRole("link", { name: "Log portion" }).click()
  await button("Whole batch, 100 g").click()
  await button("Adjust ingredients").click()
  const count = page.getByLabel("Number of servings for " + name)
  const picker = page.getByLabel("Choose serving count for " + name)
  const measure = page.getByRole("radiogroup", { name: "Measure for " + name })
  const slice = measure.getByRole("radio", { name: "Slice" })
  const grams = measure.getByRole("radio", { name: "Grams" })
  await expect(count).toHaveValue("4")
  await expect(slice).toBeChecked()
  await grams.click()
  await expect(page.getByLabel(name + " (g)")).toHaveValue("100")
  await expect(grams).toBeChecked()
  await grams.press("ArrowRight")
  await expect(slice).toBeChecked()
  await expect(count).toHaveValue("4")
  await picker.selectOption("0")
  await expect(button("Log recipe")).toBeDisabled()
  await button("Reset").click()
  await expect(count).toHaveValue("4")
  await picker.selectOption("3")
  await expect(page.getByText("3 × 25 g = 75 g")).toBeVisible()
  await expect(page.getByLabel("Portion (g)", { exact: true })).toHaveValue("75")
  await expect(page.getByText("150 kcal", { exact: true })).toBeVisible()
  await button("Log recipe").click()
  const entry = page.getByRole("link", { name: /Toast/ })
  await expect(entry).toContainText("150 kcal")
  await page.getByRole("link", { name: "Edit portion" }).press("Enter")
  await page.getByRole("heading", { name: "Toast" }).waitFor()
  await page.reload()
  await button("Adjust ingredients").click()
  await expect(count).toHaveValue("3")
  await count.fill("2,5")
  await expect(page.getByText("2,5 × 25 g = 62.5 g")).toBeVisible()
  await button("Save changes").click()
  await expect(entry).toContainText("125 kcal")
  await page.goto(recipe)
  await expect(page.locator(".recipe-ingredient")).toContainText("4 × Slice · 100 g")
})

test("add pack fractions and edit them as slices with exact saved nutrition", async ({
  page,
}, info) => {
  const name = "Seeded toast " + info.project.name
  const itemId = await addFood(page, name, {
    package_weight_grams: 400,
    serving_name: "Slice",
    serving_grams: 25,
    calories_per_100g: 200,
  })
  await createRecipe(page)
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()

  const button = (name: string) => page.getByRole("button", { name, exact: true })
  const weight = page.getByLabel("Ingredient weight (g)")
  const measure = page.getByLabel("Measure", { exact: true })
  const shares = page.getByRole("group", { name: "Share of pack" })
  const pressed = shares.getByRole("button", { pressed: true })
  const save = button("Save ingredient")
  await expect(weight).toHaveValue("100")
  await expect(pressed).toHaveCount(0)
  await button("Quarter pack, 100 g").click()
  await expect(pressed).toHaveText("¼")
  await button("Quarter pack, 100 g").click()
  await expect(pressed).toHaveCount(0)
  await button("Whole pack, 400 g").click()
  await expect(weight).toHaveValue("400")
  await button("Three quarters of a pack, 300 g").click()
  await expect(weight).toHaveValue("300")
  await button("Half pack, 200 g").click()
  await expect(weight).toHaveValue("200")
  const add = page.waitForRequest((r) => r.method() === "POST" && r.url().endsWith("/recipe_items"))
  await save.click()
  expect((await add).postDataJSON()).toEqual({ item_id: itemId, grams: 200 })
  await expect(page.getByText("400 kcal", { exact: true })).toBeVisible()
  await page.reload()
  await button("Edit " + name).press("Enter")
  await expect(pressed).toHaveText("½")
  await measure.selectOption({ label: "Slice" })
  const count = page.getByLabel("Number of servings")
  await expect(count).toHaveValue("8")
  await expect(shares).toHaveCount(0)
  await expect(save).toBeEnabled()
  await page.getByLabel("Choose serving count").selectOption("2.5")
  await expect(count).toHaveValue("2.5")
  await expect(page.getByRole("dialog")).toContainText("2.5 × 25 g = 62.5 g")
  await count.fill("0")
  await expect(save).toBeDisabled()
  await count.fill("5000")
  await expect(save).toBeDisabled()
  await count.fill("1,25")
  await expect(page.getByRole("dialog")).toContainText("31.25 g")
  await measure.selectOption("grams")
  await expect(weight).toHaveValue("31.25")
  await measure.selectOption("servings")
  const edit = page.waitForRequest(
    (r) => r.method() === "PATCH" && r.url().includes("/recipe_items/"),
  )
  await save.click()
  expect((await edit).postDataJSON()).toEqual({
    servings: 1.25,
    serving_name: "Slice",
    serving_grams: 25,
  })
  await expect(page.getByText("62.5 kcal", { exact: true })).toBeVisible()
  await page.reload()
  await expect(page.locator(".recipe-ingredient")).toContainText("1.25 × Slice · 31.25 g")
})

test("show only the measures available for each new ingredient", async ({ page }) => {
  await isolated(page)
  await createRecipe(page)
  await bread(page)
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  const group = page.getByRole("group", { name: "Share of pack" })
  const measure = page.getByLabel("Measure", { exact: true })
  await expect(group).toHaveCount(0)
  await measure.selectOption("servings")
  await expect(page.getByLabel("Number of servings")).toHaveValue("1")
  await page.getByLabel("Choose serving count").selectOption("2")
  await page.getByRole("button", { name: "Save ingredient" }).click()
  await expect(page.locator(".recipe-ingredient")).toContainText("2 × Slice · 80 g")
  await page.getByRole("button", { name: "Add ingredient" }).click()
  await oats(page)
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  await expect(measure).toHaveCount(0)
  await group.getByRole("button", { name: "Quarter pack, 187.5 g" }).click()
  const weight = page.getByLabel("Ingredient weight (g)")
  await expect(weight).toHaveValue("187.5")
  await weight.fill("22,65")
  await expect(group.getByRole("button", { pressed: true })).toHaveCount(0)
  await page.getByRole("button", { name: "Save ingredient" }).click()
  await expect(page.locator(".recipe-ingredient").filter({ hasText: "Avižiniai" })).toContainText(
    "22.65 g",
  )
})

test("a volume-only pack keeps manual grams without guessing a weight", async ({ page }, info) => {
  const name = "Apple drink " + info.project.name
  await addFood(page, name, { package_volume_ml: 500 })
  await createRecipe(page)
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  const weight = page.getByLabel("Ingredient weight (g)")
  await expect(weight).toBeVisible()
  await expect(page.getByText(/This label uses millilitres/)).toBeVisible()
  await expect(page.getByRole("group", { name: "Share of pack" })).toHaveCount(0)
  await expect(page.getByLabel("Measure", { exact: true })).toHaveCount(0)
  const save = page.getByRole("button", { name: "Save ingredient" })
  await weight.fill("0")
  await expect(save).toBeDisabled()
  await weight.fill("1.234")
  await expect(save).toBeDisabled()
  await weight.fill("98,5")
  await save.click()
  await expect(page.locator(".recipe-ingredient")).toContainText("98.5 g")
})

test("distinguish a missing pack conversion from a missing nutrient when logging", async ({
  page,
}, info) => {
  const name = "Pepper dressing " + info.project.name
  await addFood(page, name, {
    package_volume_ml: 85,
    calories_per_100ml: 19,
    fat_per_100ml: 0.5,
    carbohydrate_per_100ml: 2.5,
    protein_per_100ml: 0.6,
    salt_per_100ml: 10,
  })
  await createRecipe(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  await page.getByLabel("Ingredient unit").selectOption("g")
  await page.getByLabel("Ingredient weight (g)").fill("10")
  await btn("Save ingredient").click()
  const warning = page.locator(".nutrition-gaps")
  await expect(warning).toContainText("net weight of the 85 ml pack")
  await expect(warning).not.toContainText("Missing values")
  await expect(warning.getByRole("link", { name: "Edit food" })).toHaveCount(0)
  await btn("Add ingredient").click()
  await bread(page)
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  let respond!: () => void
  const pause = new Promise<void>((resolve) => {
    respond = resolve
  })
  await page.route(
    "**/recipes/*/nutrition",
    async (route) => {
      await pause
      await route.continue()
    },
    { times: 1 },
  )
  await btn("Save ingredient").click()
  try {
    await expect(btn("Log portion")).toBeDisabled()
  } finally {
    respond()
  }
  await page.getByRole("link", { name: "Log portion" }).click()
  await expect(btn("Whole batch, 110 g")).toBeVisible()
  const sauce = warning.getByRole("listitem").filter({ hasText: name })
  await expect(sauce).toContainText("10 g portion")
  await expect(sauce).not.toContainText("Missing values")
  await expect(warning.getByRole("listitem")).toHaveCount(1)
  await btn("Adjust ingredients").click()
  const weight = page.getByLabel(/Pepper dressing.*\(g\)/)
  await weight.fill("20")
  await expect(sauce).toContainText("20 g portion")
  await weight.fill("0")
  await expect(warning).toHaveCount(0)
  await expect(page.getByText("220 kcal", { exact: true })).toBeVisible()
  await btn("Reset").click()
  await expect(sauce).toBeVisible()
  await btn("Log recipe").click()
  await page.getByRole("link", { name: "Edit portion" }).press("Enter")
  await expect(sauce).toContainText("net weight of the 85 ml pack")
  await expect(warning).toContainText("labels saved when you logged it")
})

test("add a liquid to a saved diary entry and keep its selected batch share", async ({
  page,
}, info) => {
  const name = "Extra juice " + info.project.name
  await addFood(page, name, { package_volume_ml: 500, calories_per_100ml: 40 })
  await createRecipe(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await bread(page)
  await button("Add ingredient").click()
  await button("Save ingredient").click()
  await page.getByRole("link", { name: "Log portion" }).click()
  await button("Whole batch, 100 g").click()
  await button("Log recipe").click()
  const row = page.locator("a.log")
  await expect(row).toContainText("220 kcal")
  const edit = page.getByRole("link", { name: "Edit portion" })
  await edit.press("Enter")
  await button("Adjust ingredients").click()
  const addJuice = async () => {
    await button("Add ingredient").click()
    await page.getByLabel("Search foods").fill(name)
    await page.getByRole("button", { name: new RegExp(name) }).click()
    await button("Half pack, 250 ml").click()
    await button("Add to this log").click()
  }
  await addJuice()
  await expect(button("Whole batch")).toHaveAttribute("aria-pressed", "true")
  await expect(page.getByText("320 kcal", { exact: true })).toBeVisible()
  await button("Reset").click()
  await expect(button("Whole batch, 100 g")).toHaveAttribute("aria-pressed", "true")
  await expect(button("Save changes")).toBeDisabled()
  await addJuice()
  await button("Half batch").click()
  await button("Save changes").click()
  await expect(row).toContainText("160 kcal")
  await page.reload()
  await edit.press("Enter")
  await expect(button("Half batch")).toHaveAttribute("aria-pressed", "true")
  await button("Adjust ingredients").click()
  await expect(page.getByLabel(name + " (ml)")).toHaveValue("250")
  await button("Remove " + name + " from this log").click()
  await expect(page.getByText("110 kcal", { exact: true })).toBeVisible()
  await button("Undo").click()
  await expect(page.getByLabel(name + " (ml)")).toHaveValue("250")
  await expect(button("Save changes")).toBeDisabled()
})

test("measure liquid in ml, adjust a share, and reopen its original nutrition", async ({
  page,
}, info) => {
  const name = "Citrus juice " + info.project.name
  await addFood(page, name, {
    package_volume_ml: 500,
    calories_per_100ml: 40,
    protein_per_100ml: 1,
    fat_per_100ml: 0,
    carbohydrate_per_100ml: 9,
    salt_per_100ml: 0,
  })
  await createRecipe(page)
  const button = (name: string) => page.getByRole("button", { name, exact: true })
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  await expect(page.getByLabel("Volume (ml)")).toHaveValue("100")
  await button("Half pack, 250 ml").click()
  await button("Save ingredient").click()
  await expect(page.locator(".recipe-ingredient")).toContainText("250 ml")
  await expect(page.getByText("100 kcal", { exact: true })).toBeVisible()
  await button("Edit " + name).press("Enter")
  await expect(page.getByText("Already saved as 250 ml.")).toBeVisible()
  await expect(button("Done")).toBeEnabled()
  await page.getByLabel("Volume (ml)").fill("199.1")
  await button("Save ingredient").click()
  await page.getByRole("link", { name: "Log portion" }).click()
  const nutrition = page.getByRole("form", { name: "Log recipe portion" }).locator("dd")
  const whole = ["79.64 kcal", "1.99 g", "17.92 g", "0 g", "0 g"]
  await expect(page.getByRole("heading", { name: "Whole recipe" })).toBeVisible()
  await expect(nutrition).toHaveText(whole)
  await expect(button("Log recipe")).toBeDisabled()
  await button("Whole batch").click()
  await expect(nutrition).toHaveText(whole)
  await button("Whole batch").click()
  await expect(button("Log recipe")).toBeDisabled()
  await expect(nutrition).toHaveText(whole)
  await button("Half batch").click()
  await expect(page.getByText("39.82 kcal", { exact: true })).toBeVisible()
  await button("Adjust ingredients").click()
  await page.getByLabel(name + " (ml)").fill("150")
  await expect(page.getByText("30 kcal", { exact: true })).toBeVisible()
  await button("Log recipe").click()
  await page.getByRole("link", { name: "Edit portion" }).press("Enter")
  await expect(button("Half batch")).toHaveAttribute("aria-pressed", "true")
  await button("Whole batch").click()
  await expect(page.getByText("60 kcal", { exact: true })).toBeVisible()
  await button("Save changes").click()
  await expect(page.getByRole("link", { name: /Toast/ })).toContainText("Whole batch")
})
