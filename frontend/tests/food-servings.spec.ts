import { test, expect } from "@playwright/test"
import { isolated, login, logout, register } from "./helpers"

test("configure two serving sizes and use both in the diary and a recipe", async ({
  page,
}, info) => {
  test.setTimeout(80000)
  await isolated(page)
  await page.goto("/foods/new")
  await login(page)
  const name = "Vine tomatoes " + info.project.name
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  const names = page.getByLabel("Serving name")
  const grams = page.getByLabel("Serving weight (g)")
  await page.getByLabel("Food name").fill(name)
  await page.getByLabel("Net weight (g)").fill("1000")
  await page.getByLabel("Energy (kcal)").fill("18")
  await names.first().fill("Tomato")
  await grams.first().fill("120")
  await btn("Add serving size").click()
  await names.last().fill(" tomato ")
  await grams.last().fill("20")
  await btn("Save food").click()
  await expect(page.getByText("Use a different name for each serving.")).toBeVisible()
  await names.last().fill("Slice")
  await btn("Save food").click()
  await expect(btn("Edit food")).toBeVisible()
  await btn("Edit food").click()
  await expect(names).toHaveCount(2)
  await expect(names.last()).toHaveValue("Slice")
  await expect(grams.last()).toHaveValue("20")
  await btn("Add serving size").click()
  await names.last().fill("Piece")
  await grams.last().fill("10")
  await btn("Remove serving 3").click()
  await btn("Save food").click()
  await expect(btn("Edit food")).toBeVisible()
  const url = page.url().replace(/\/manage.*$/, "")
  await logout(page)
  await page.goto(url)
  await register(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()

  const measure = page.getByLabel("Measure", { exact: true })
  const counts = page.getByLabel("Choose serving count")
  await expect(btn("Edit food")).toHaveCount(0)
  await expect(measure.locator("option")).toHaveText(["Grams", "Tomato", "Slice"])
  await measure.selectOption({ label: "Slice" })
  await counts.selectOption("3")
  await expect(page.getByText("10.8 kcal", { exact: true })).toBeVisible()
  await btn("Save to diary").click()
  await expect(page.getByText(/logged · 3 × Slice · 60 g/)).toBeVisible()
  await page.reload()
  const line = page.getByRole("link", { name: new RegExp(name) })
  await expect(line).toBeVisible()
  await page.getByRole("link", { name: "Edit portion", exact: true }).press("Enter")
  await expect(measure.locator("option:checked")).toHaveText("Slice")
  await measure.selectOption({ label: "Tomato" })
  await expect(counts).toHaveValue("3")
  await expect(page.getByText("64.8 kcal", { exact: true })).toBeVisible()
  await btn("Save changes").click()
  await expect(line).toContainText("3 × Tomato")
  await expect(line).toContainText("360 g")

  await page.goto("/recipes")
  await btn("New recipe").click()
  await page.getByLabel("Recipe name").fill("Tomato salad")
  await btn("Create recipe").click()
  await btn("Add ingredient").click()
  await page.getByLabel("Search foods").fill(name)
  await page.getByRole("button", { name: new RegExp(name) }).click()
  await page.getByRole("button", { name: "Add ingredient", exact: true }).click()
  await measure.selectOption({ label: "Tomato" })
  await expect(page.getByRole("dialog")).toContainText("120 g")
  await measure.selectOption({ label: "Slice" })
  await counts.selectOption("2.5")
  await expect(page.getByRole("dialog")).toContainText("2.5 × 20 g = 50 g")
  await btn("Save ingredient").click()
  await expect(page.locator(".recipe-ingredient")).toContainText("50 g")
})

test("remove one saved measure, then the last, without changing the package", async ({
  page,
}, info) => {
  await isolated(page)
  await page.goto("/foods")
  await login(page)
  const result = await page.request.post("/api/v1/items", {
    headers: { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin },
    data: {
      name: "Sandwich loaf " + info.project.name,
      package_weight_grams: 500,
      serving_sizes: [
        { name: "Loaf", grams: 500 },
        { name: "Slice", grams: 25 },
      ],
    },
  })
  expect(result.ok()).toBe(true)
  const { item } = await result.json()
  await page.goto("/foods/" + item.id + "/edit")
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("Remove serving 1").click()
  await expect(page.getByLabel("Serving name")).toHaveValue("Slice")
  await btn("Save food").click()
  await btn("Edit food").click()
  await expect(page.getByLabel("Serving name")).toHaveValue("Slice")
  await btn("Remove serving 1").click()
  await btn("Save food").click()
  await btn("Log food").click()
  await expect(btn("Whole pack, 500 g")).toBeVisible()
  await expect(page.getByLabel("Measure", { exact: true })).toHaveCount(0)
})
