import { expect, test } from "@playwright/test"
import { isolated, register } from "./helpers"

test("daily goals distinguish zero, blanks and unchanged targets across reloads", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/")
  await register(page)
  const open = page.getByRole("button", { name: /^(Edit|Set) goals$/ })
  const save = page.getByRole("button", { name: "Save goals" })
  const energy = page.getByLabel("Energy (kcal)")
  const protein = page.getByLabel("Protein (g)")
  await expect(open).toHaveText("Set goals")
  if (page.viewportSize()!.width < 600) {
    const details = page.getByRole("button", { name: "All nutrients" })
    await expect(page.getByRole("link", { name: "Add food to Breakfast" })).toBeInViewport()
    await expect(page.locator("#daily-nutrients")).toBeHidden()
    await details.click()
    await page.reload()
    await expect(page.locator("#daily-nutrients")).toBeVisible()
    await details.click()
  }
  await open.click()
  await expect(energy).toHaveValue("")
  await save.click()
  await expect(page.getByRole("alert")).toContainText("at least one")
  await energy.fill("0")
  await protein.fill("-1")
  await save.click()
  await expect(protein).toHaveAttribute("aria-invalid", "true")
  await protein.fill("92,5")
  await page.route("**/nutrition_goals", (r) => r.fulfill({ status: 503, json: {} }), { times: 1 })
  await save.click()
  await expect(page.getByRole("alert")).toContainText("may have been saved")
  await expect(protein).toHaveValue("92,5")
  await save.click()
  await expect(page.getByRole("dialog")).toHaveCount(0)
  await expect(
    page.getByText("92.5 g", { exact: true }).filter({ visible: true }).first(),
  ).toBeVisible()
  await open.click()
  await expect(energy).toHaveValue("0")
  await protein.fill("95")
  await save.click()
  await expect(
    page.getByText("95 g", { exact: true }).filter({ visible: true }).first(),
  ).toBeVisible()
  await page.reload()
  await open.click()
  await expect(energy).toHaveValue("0")
  await protein.fill("")
  await save.click()
  await expect(page.getByRole("dialog")).toHaveCount(0)
  await page.reload()
  await open.click()
  await expect(energy).toHaveValue("0")
  await expect(protein).toHaveValue("")
})
