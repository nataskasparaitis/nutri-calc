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
test("admins see the attribution and explicitly choose to use an estimate", async ({ page }) => {
  await isolated(page)
  let approved = false
  const match = {
    id: 3,
    item_id: 5,
    name: "Obuolys",
    pack: {},
    source: "composition",
    source_name: "Apple, unspecified, raw (06.758)",
    source_url: "https://www.matvaretabellen.no/en/apple-unspecified-raw/",
    reason: "generic_estimate",
    unit: "g",
    source_unit: "g",
    current: {},
    proposed: {
      calories_per_100g: 46,
      protein_per_100g: 0,
      fat_per_100g: 0,
      carbohydrate_per_100g: 10.1,
      salt_per_100g: 0,
    },
    can_accept: true,
  }
  await page.route("**/nutrition_matches**", (r) => {
    if (r.request().method() === "PATCH") {
      expect(r.request().postDataJSON().decision).toBe("accept")
      approved = true
      return r.fulfill({ json: { state: "accepted" } })
    }
    return r.fulfill({
      json: {
        matches: approved ? [] : [match],
        pagination: {
          current_page: 1,
          total_pages: 1,
          total_entries: approved ? 0 : 1,
          per_page: 5,
        },
      },
    })
  })
  await page.goto("/catalog?review=nutrition")
  await login(page)
  await page.setViewportSize({ width: 320, height: 750 })
  await expect(page.getByText("Estimate for raw produce")).toBeVisible()
  await expect(page.getByRole("link", { name: /Apple, unspecified/ })).toHaveAttribute(
    "href",
    match.source_url,
  )
  await expect(page.getByRole("button", { name: "Fill missing values" })).toHaveCount(0)
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
  await page.getByRole("button", { name: "Use estimate" }).click()
  await expect(page.getByText("Saved estimate for Obuolys")).toBeVisible()
  expect(approved).toBe(true)
})

test("review an explicit change in reference unit", async ({ page }) => {
  await isolated(page)
  let approved = false
  const match = {
    id: 1,
    item_id: 3,
    name: "Hot pepper sauce",
    pack: { package_volume_ml: 85 },
    source: "manufacturer",
    source_name: "Hot pepper sauce 85 ml",
    source_url: "https://example.org/label",
    reason: "label_correction",
    current: {
      calories_per_100ml: 18,
      fat_per_100ml: 0.5,
      salt_per_100ml: 10,
      protein_per_100ml: 0.6,
      carbohydrate_per_100ml: 2.5,
    },
    proposed: {
      calories_per_100g: 18,
      fat_per_100g: 0.5,
      salt_per_100g: 10,
      protein_per_100g: 0.6,
      carbohydrate_per_100g: 2.5,
    },
    unit: "ml",
    source_unit: "g",
    can_accept: true,
  }
  await page.route("**/nutrition_matches**", (r) => {
    if (r.request().method() === "PATCH") {
      approved = r.request().postDataJSON().decision === "accept"
      return r.fulfill({ json: { state: "accepted" } })
    }
    return r.fulfill({
      json: {
        matches: approved ? [] : [match],
        pagination: { total_pages: 1, total_entries: 1, current_page: 1, per_page: 5 },
      },
    })
  })
  await page.goto("/catalog")
  await login(page)
  await page.getByRole("button", { name: "Review nutrition" }).click()
  await expect(page.getByText("Hot pepper sauce", { exact: true })).toBeVisible()

  const replace = page.getByRole("button", { name: "Replace label" })
  await expect(replace).toBeDisabled()
  await expect(page.getByRole("columnheader", { name: "Source per 100 g" })).toBeVisible()
  await page.getByRole("checkbox", { name: /I checked/ }).check()
  await replace.click()
  await expect(page.getByText("No suggestions to review")).toBeVisible()
  expect(approved).toBe(true)
})

test("verify the label reference without a default unit", async ({ page }) => {
  await isolated(page)
  let decision = ""
  const match = {
    id: 1,
    item_id: 3,
    name: "Hot pepper sauce",
    pack: { package_volume_ml: 85 },
    source: "rimi",
    source_name: "Hot pepper sauce 85 ml",
    source_url: "https://example.org/label",
    reason: "unknown_unit",
    current: {},
    proposed: { calories: 18, fat: 0.5, salt: 10, protein: 0.6, carbohydrate: 2.5 },
    unit: null,
    source_unit: null,
    can_accept: true,
  }
  await page.route("**/nutrition_matches**", (r) => {
    if (r.request().method() === "PATCH") {
      decision = r.request().postDataJSON().decision
      return r.fulfill({ json: { state: "accepted" } })
    }
    return r.fulfill({
      json: {
        matches: decision ? [] : [match],
        pagination: { total_pages: 1, total_entries: 1, current_page: 1, per_page: 5 },
      },
    })
  })
  await page.goto("/catalog")
  await login(page)
  await page.getByRole("button", { name: "Review nutrition" }).click()

  const confirm = page.getByRole("button", { name: "Confirm unit" })
  await expect(confirm).toBeDisabled()
  await expect(page.getByRole("row", { name: /Energy/ })).toContainText("18 kcal")
  await expect(page.getByRole("row", { name: /Salt/ })).toContainText("10 g")
  const unit = page.getByRole("combobox", { name: /nutrition label/ })
  await expect(unit).toHaveValue("")
  await unit.selectOption({ label: "Per 100 g" })
  await confirm.click()
  await expect(page.getByText("No suggestions to review")).toBeVisible()
  expect(decision).toBe("accept_g")
})
