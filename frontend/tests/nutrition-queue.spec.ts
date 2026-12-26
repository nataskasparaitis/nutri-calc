import { expect, test } from "@playwright/test"
import { isolated, login, register } from "./helpers"

test("regular users cannot open the nutrition queue or fetch its records", async ({ page }) => {
  await isolated(page)
  const requests: string[] = []
  page.on("request", (r) => {
    if (r.url().includes("nutrition_matches")) requests.push(r.url())
  })
  await page.goto("/catalog?review=nutrition")
  await register(page)
  await expect(page.getByText("Page not found")).toBeVisible()
  expect(requests).toEqual([])
})

test("admins compare sources, handle a stale decision and fill only gaps", async ({ page }) => {
  await isolated(page)
  const example = {
    id: 9,
    item_id: 3,
    name: "Milk",
    source: "catalog",
    source_name: "Milk 2.5%",
    source_url: "/foods/7",
    reason: "different_pack",
    source_pack: { package_volume_ml: 1500 },
    pack: { package_volume_ml: 500 },
    unit: "ml",
    source_unit: "ml",
    current: { salt_per_100ml: 0 },
    proposed: { salt_per_100ml: 0.1, protein_per_100ml: 3 },
    can_accept: true,
  }
  let matches = [example]
  const decisions: string[] = []
  await page.route("**/nutrition_matches**", (r) => {
    if (r.request().method() === "PATCH") {
      const decision = r.request().postDataJSON().decision
      decisions.push(decision)
      if (decisions.length === 1) {
        matches = [{ ...example, can_accept: false }]
        return r.fulfill({ status: 409, json: { code: 1 } })
      }
      matches = decision === "dismiss" ? [{ ...example, id: 10 }] : []
      return r.fulfill({ json: { state: decision === "dismiss" ? "dismissed" : "accepted" } })
    }
    return r.fulfill({
      json: {
        matches,
        pagination: {
          total_pages: matches.length,
          total_entries: matches.length,
          current_page: 1,
          per_page: 5,
        },
      },
    })
  })
  await page.goto("/catalog")
  await login(page)
  await page.setViewportSize({ width: 320, height: 750 })
  await page.getByRole("button", { name: "Review nutrition" }).click()
  const fill = page.getByRole("button", { name: "Fill missing values" })
  await expect(page.getByText("Source pack · 1.5 L")).toBeVisible()
  await expect(page.getByText("500 ml", { exact: true })).toBeVisible()
  await expect(page.getByRole("row", { name: /Salt/ })).toContainText("0 g")
  await expect(page.getByRole("row", { name: /Protein/ }).locator("strong")).toContainText("3 g")
  await expect(page.getByRole("link", { name: /Milk 2.5/ })).toHaveAttribute("href", "/foods/7")
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
  await fill.click()
  await expect(page.getByRole("alert")).toContainText("changed")
  await page.getByText("Reload queue").click()
  await expect(fill).toHaveCount(0)
  await page.getByRole("button", { name: "Dismiss" }).click()
  await fill.click()
  await expect(page.getByText("No suggestions to review")).toBeVisible()
  expect(decisions).toEqual(["accept", "dismiss", "accept"])
})
