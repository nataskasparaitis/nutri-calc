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
  const weight = page.getByLabel("Ingredient weight (g)")
  await weight.fill("200")
  await btn("Save ingredient").click()
  await expect(page.getByText("440 kcal", { exact: true })).toBeVisible()
  await btn("Add ingredient").click()
  await page.getByLabel("Search foods").fill("Avižiniai dribsniai")
  await page.getByRole("button", { name: /Avižiniai dribsniai/ }).click()
  await weight.fill("80")
  await btn("Save ingredient").click()
  await expect(page.getByText("720 kcal", { exact: true })).toBeVisible()
  const recipe = page.url()
  await page.getByRole("link", { name: "Log portion" }).click()
  await btn("Adjust ingredients").click()
  const oats = page.getByLabel("Avižiniai dribsniai (g)")
  await oats.fill("-1")
  await expect(btn("Log recipe")).toBeDisabled()
  await btn("Reset").click()
  await expect(oats).toHaveValue("80")
  await oats.fill("60")
  await expect(page.getByLabel("Portion weight (g)", { exact: true })).toHaveValue("260")
  await expect(page.getByText("650 kcal", { exact: true })).toBeVisible()
  await expect(btn("Estimate cost")).toBeEnabled()
  await btn("Log recipe").click()
  const diary = page.getByRole("link", { name: /Oats and bread/ })
  await expect(diary).toContainText("650 kcal")
  await expect(diary).toContainText("260 g")
  await diary.click()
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
  const portion = page.getByLabel("Portion weight (g)", { exact: true })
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
