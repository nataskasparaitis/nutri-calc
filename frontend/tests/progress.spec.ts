import { test, expect } from "@playwright/test"
import { isolated, login } from "./helpers"
test("nutrition trends keep dates and show partial values without averaging missing nutrients", async ({
  page,
}) => {
  const reports: string[] = []
  page.on("request", (r) => {
    if (/nutrition\/(history|summary)\?/.test(r.url())) reports.push(r.url())
  })
  await isolated(page)
  await page.goto("/progress?from=2025-03-29&to=2025-03-30")
  await login(page)
  await expect(page.getByRole("row", { name: /Energy/ })).toContainText("27500 kcal")
  await expect(page.getByRole("row", { name: /Fiber/ })).toContainText("Unknown")
  expect(reports).toHaveLength(1)
  expect(reports[0]).toContain("summary=true")
  await page.getByRole("button", { name: /29 Mar 2025/ }).click()
  await page.getByText("Open diary").click()
  await expect(page.getByText("0 logged")).toBeVisible()
  await page.goBack()
  await page.getByText("Show table").click()
  await expect(page.getByRole("link", { name: "2025-03-30" })).toBeVisible()
  await page.getByText("Custom", { exact: true }).click()
  await page.getByLabel("From", { exact: true }).fill("2024-01-01")
  await page.getByLabel("To", { exact: true }).fill("2025-01-01")
  await expect(page.getByText("Apply dates")).toBeDisabled()
  await page.getByLabel("To", { exact: true }).fill("2024-12-31")
  await page.getByText("Apply dates").click()
  await expect(page.getByText("Nutrition over 366 days")).toBeVisible()
  await page.setViewportSize({ width: 320, height: 680 })
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBe(320)
})
