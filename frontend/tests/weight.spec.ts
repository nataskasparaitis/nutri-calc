import { test, expect } from "@playwright/test"
import { isolated, register } from "./helpers"
test("weight history handles commas, duplicate days, corrections and deletion", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/progress?view=weight")
  await register(page)
  const record = page.getByRole("button", { name: "Record weight" })
  await record.click()
  const date = page.getByLabel("Measured on")
  const kg = page.getByLabel("Weight (kg)")
  await date.fill("2025-03-30")
  await kg.fill("72,05")
  await page.getByText("Save weight").click()
  await expect(page.getByText("Latest weight · 72.05 kg")).toBeVisible()
  await record.click()
  await date.fill("2025-03-30")
  await kg.fill("71")
  await page.getByText("Save weight").click()
  await expect(page.getByText(/already has a measurement/)).toBeVisible()
  await page.getByRole("button", { name: "Close" }).click()
  await page.getByRole("button", { name: "Edit 2025-03-30" }).click()
  await kg.fill("72")
  await date.fill("2025-03-29")
  await page.getByText("Save weight").click()
  await page.getByRole("button", { name: "Edit 2025-03-29" }).click()
  await page.getByText("Delete measurement").click()
  await page.getByText("Confirm deletion").click()
  await expect(page.getByText(/Record a measurement to start/)).toBeVisible()
})
test("weight history opens the newest page and keeps the latest while paging back", async ({
  page,
}) => {
  await isolated(page)
  await page.route("**/weight_entries?*", (route) => {
    const n = Number(new URL(route.request().url()).searchParams.get("page"))
    return route.fulfill({
      json: {
        weight_entries: [{ id: n, measured_on: "2025-0" + n + "-01", kilograms: n + 70 }],
        pagination: { current_page: n, total_pages: 2, total_entries: 31, per_page: 30 },
      },
    })
  })
  await page.goto("/progress?view=weight")
  await register(page)
  await expect(page.getByText("2 of 2")).toBeVisible()
  await page.getByText("Previous", { exact: true }).click()
  await expect(page.getByRole("button", { name: "Edit 2025-01-01" })).toBeVisible()
  await expect(page.getByText("Latest weight · 72 kg")).toBeVisible()
})
