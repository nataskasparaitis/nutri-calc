import { test, expect } from "@playwright/test"
import { isolated, register, login, bread } from "./helpers"

test("copy day retries the same operation across a lost response and includes every page", async ({
  page,
}, info) => {
  await isolated(page)
  const to = info.project.name === "phone" ? "2025-02-13" : "2025-02-14"
  await page.goto("/?date=2025-03-30")
  await login(page)
  await expect(page.getByText("125 logged")).toBeVisible()
  const keys: string[] = []
  await page.route("**/food_log_entries/copy_day", async (route) => {
    keys.push(route.request().headers()["idempotency-key"] ?? "")
    const response = await route.fetch()
    if (keys.length === 1) return route.abort()
    return route.fulfill({ response })
  })
  await page.getByText("Copy day", { exact: true }).click()
  await page.getByLabel("Copy to").fill("2025-03-30")
  const submit = page.getByRole("button", { name: "Copy all entries" })
  await expect(submit).toBeDisabled()
  await page.getByLabel("Copy to").fill(to)
  await submit.click()
  await page.getByRole("button", { name: "Retry copy" }).click()
  await expect(page.getByText("125 entries added to " + to + ".")).toBeVisible()
  expect(keys).toHaveLength(2)
  expect(keys[0]).toBeTruthy()
  expect(keys[0]).toEqual(keys[1])
  await page.getByText("View updated day").click()
  await expect(page).toHaveURL(new RegExp("date=" + to))
  await expect(page.getByText("125 logged")).toBeVisible()
  await expect(page.getByRole("link", { name: /Ruginė/ }).first()).toContainText("220 kcal")
})
test("copy day reports empty days and a single portion can be duplicated in place", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/?date=2026-03-14")
  await register(page)
  await page.getByText("Copy day").click()
  await page.getByLabel("Copy to").fill("2026-03-15")
  await page.getByText("Copy all entries").click()
  await expect(page.getByText(/Nothing logged on/)).toBeVisible()
  await page.getByText("Done", { exact: true }).click()
  await page.getByRole("link", { name: "Add food to Lunch" }).click()
  await bread(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await page.getByLabel("Weight (g)", { exact: true }).fill("40")
  await page.getByRole("button", { name: "Save to diary" }).click()
  const entry = page.getByRole("link", { name: /Ruginė/ })
  await page.getByRole("link", { name: "Edit portion", exact: true }).press("Enter")
  await page.getByText("Copy portion").click()
  await page.getByLabel("Copy to").fill("2026-03-14")
  await page.getByText("Add a copy").click()
  await page.getByText("View updated day").click()
  await expect(entry).toHaveCount(2)
  await expect(
    page
      .locator(".meal")
      .filter({ hasText: "Lunch" })
      .getByRole("link", { name: /Ruginė/ }),
  ).toHaveCount(2)
})
