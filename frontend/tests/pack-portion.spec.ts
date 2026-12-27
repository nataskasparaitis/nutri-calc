import { expect, test } from "@playwright/test"
import { isolated, login, logout, register } from "./helpers"

test("the food label stays separate from a chosen portion and saved diary weight", async ({
  page,
}, info) => {
  await isolated(page)
  await page.goto("/foods")
  await login(page)
  const name = "ZZZ Pizza Salami " + info.project.name
  const created = await page.request.post("/api/v1/items", {
    headers: { "X-Nutri-Client": "web", Origin: new URL(page.url()).origin },
    data: { name, package_weight_grams: 370, calories_per_100g: 240, salt_per_100g: 1.5 },
  })
  expect(created.ok()).toBe(true)
  const { item } = await created.json()
  await logout(page)
  await page.goto("/foods/" + item.id + "?meal=dinner")
  await register(page)

  const weight = page.getByLabel("Weight (g)", { exact: true })
  const whole = page.getByRole("button", { name: "Whole pack, 370 g" })
  const half = page.getByRole("button", { name: "Half pack, 185 g" })
  const log = page.getByRole("button", { name: "Log food", exact: true })
  const label = page.getByRole("heading", { name: "Nutrition per 100 g" })
  const pressed = page
    .getByRole("group", { name: "Share of pack" })
    .getByRole("button", { pressed: true })
  await expect(label).toBeVisible()
  await expect(page.getByText("240 kcal")).toBeVisible()
  await expect(page.getByText("888 kcal")).toHaveCount(0)
  await expect(weight).toHaveValue("")
  await expect(pressed).toHaveCount(0)
  await expect(log).toBeDisabled()
  await weight.press("Enter")
  await expect(label).toBeVisible()
  await whole.click()
  await expect(label).toHaveCount(0)
  await expect(weight).toHaveValue("370")
  await expect(whole).toHaveAttribute("aria-pressed", "true")
  await expect(page.getByText("Whole pack · 370 g · Dinner")).toBeVisible()
  await expect(page.getByText("888 kcal")).toBeVisible()
  await expect(log).toBeInViewport()
  await page.getByText("Nutrition per 100 g").click()
  await expect(page.getByText("240 kcal")).toBeVisible()
  await half.click()
  await expect(weight).toHaveValue("185")
  await expect(page.getByText("444 kcal")).toBeVisible()
  await expect(page.getByText("2.78 g")).toBeVisible()
  await half.click()
  await expect(pressed).toHaveCount(0)
  await expect(label).toBeVisible()
  await expect(weight).toHaveValue("")
  await expect(log).toBeDisabled()
  await weight.fill("100")
  await expect(page.getByRole("heading", { name: "Your portion · 100 g · Dinner" })).toBeVisible()
  await expect(page.getByText("Nutrition per 100 g")).toHaveCount(0)
  await expect(log).toBeEnabled()
  await weight.fill("92,5")
  await expect(page.getByRole("button", { name: "Quarter pack, 92.5 g" })).toHaveAttribute(
    "aria-pressed",
    "true",
  )
  await weight.fill("400")
  await expect(pressed).toHaveCount(0)
  await expect(page.getByText("960 kcal")).toBeVisible()
  await weight.clear()
  await expect(log).toBeDisabled()
  await expect(label).toBeVisible()
  await expect(page.getByText("240 kcal")).toBeVisible()
  await whole.click()
  await log.click()
  await expect(page.getByRole("status").filter({ hasText: name })).toContainText("370 g · 888 kcal")
  await page.reload()
  const entry = page.getByRole("link", { name: new RegExp(name) }).first()
  await expect(entry).toContainText("888 kcal")
  await entry.click()
  await expect(weight).toHaveValue("370")
})
