import { test, expect } from "@playwright/test"
import { isolated, login, register } from "./helpers"
test("barcode lookup is local first and separates unavailable and missing products", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/foods")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  let shared = 0
  await page.route("**/barcode_lookup?*", (route) => {
    const external = new URL(route.request().url()).searchParams.has("external")
    if (external) shared++
    return route.fulfill({
      json: { status: external && shared === 1 ? "unavailable" : "not_found" },
    })
  })
  await btn("Scan or look up barcode").click()
  const code = page.getByLabel("Product barcode")
  await code.fill("00000000")
  await btn("Find in catalog").click()
  await expect(page.getByText(/check digit/)).toBeVisible()
  await code.fill("01234565")
  await btn("Find in catalog").click()
  await expect(btn("Check Open Food Facts")).toBeVisible()
  await expect(btn("Find in catalog")).toHaveCount(0)
  await code.press("Enter")
  await expect(btn("Check Open Food Facts")).toBeVisible()
  expect(shared).toBe(0)
  await expect(btn("Review food draft")).toHaveCount(0)
  await btn("Check Open Food Facts").click()
  await btn("Retry Open Food Facts").click()
  await expect(page.getByText("No match in Open Food Facts.")).toBeVisible()
  await btn("Back to search").click()
  await expect(page.getByLabel("Search foods")).toBeVisible()
})
test("barcode lookup verifies a suggestion before saving and resolves locally afterwards", async ({
  page,
}, info) => {
  await isolated(page)
  const barcode = info.project.name === "phone" ? "036000291452" : "01234565"
  await page.route("**/barcode_lookup?*external=true", (route) =>
    route.fulfill({
      json: {
        status: "suggestion",
        source: "Open Food Facts (ODbL)",
        source_url: "https://world.openfoodfacts.org/product/" + barcode,
        suggestion: {
          name: "Varškė " + info.project.name,
          nutriments: { proteins_100g: 12, "energy-kcal_100g": 110 },
        },
      },
    }),
  )
  await page.goto("/foods")
  await login(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  async function lookup() {
    await btn("Scan or look up barcode").click()
    await page.getByLabel("Product barcode").fill(barcode)
    await btn("Find in catalog").click()
  }
  await lookup()
  await btn("Check Open Food Facts").click()
  await expect(page.getByText("Unknown").first()).toBeVisible()
  await page.getByRole("checkbox").check()
  await btn("Review food draft").click()
  await expect(page.getByRole("dialog")).toHaveCount(0)
  await expect(page.getByLabel("Barcode (optional)")).toHaveValue(barcode)
  await expect(page.getByLabel("Salt (g)")).toHaveValue("")
  await expect(page.getByLabel("Protein (g)")).toHaveValue("12")
  await btn("Save food").click()
  await btn("Edit food").waitFor()
  await page.goto("/foods")
  await lookup()
  await expect(btn("Log food")).toBeVisible()
})
