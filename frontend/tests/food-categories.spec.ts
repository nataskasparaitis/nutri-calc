import { test, expect } from "@playwright/test"
import { isolated, login } from "./helpers"

test("filters the catalog, keeps a meal and resets on each collection", async ({ page }) => {
  await isolated(page)
  await page.goto("/foods?meal=lunch&page=2")
  await login(page)
  const small = (page.viewportSize()?.width ?? 0) < 960
  const filter = page.getByRole("combobox", { name: "Category" })
  const choose = async () => {
    if (small) await filter.selectOption("bakery")
    else await page.getByRole("button", { name: "Bread & bakery" }).click()
    await expect(page).toHaveURL(/category=bakery/)
    expect(new URL(page.url()).searchParams.get("page")).toBeNull()
  }
  await choose()
  await expect(page.getByText("Ruginė duona 100%_LT")).toBeVisible()
  await expect(page.getByText("Avižiniai dribsniai")).toHaveCount(0)
  for (const name of ["Favorites", "Recent", "Frequent", "All foods"]) {
    await page.getByRole("button", { name, exact: true }).click()
    await expect(page).not.toHaveURL(/category=/)
    if (small) await expect(filter).toHaveValue("")
    else
      await expect(page.getByRole("button", { name: "Everything", exact: true })).toHaveAttribute(
        "aria-pressed",
        "true",
      )
    await choose()
    expect(new URL(page.url()).searchParams.get("meal")).toBe("lunch")
  }
  await page.setViewportSize({ width: 320, height: 700 })
  await expect(filter).toHaveValue("bakery")
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})

test("Other foods follows the collection across desktop and phone", async ({ page }) => {
  await isolated(page)
  await page.goto("/foods")
  await login(page)
  const small = (page.viewportSize()?.width ?? 0) < 960
  const filter = page.getByRole("complementary", { name: "Categories" })
  const option = (name: string) =>
    small
      ? filter.locator("option").filter({ hasText: name })
      : filter.getByRole("button", { name, exact: true })
  await expect(option("Other foods")).toHaveCount(1)
  await expect(option("Alcohol & alcohol-free")).toHaveCount(1)
  await page.getByRole("button", { name: "Recent", exact: true }).click()
  await expect(page.getByText("Ruginė duona 100%_LT")).toBeVisible()
  await expect(option("Other foods")).toHaveCount(0)
  await page.getByRole("button", { name: "All foods", exact: true }).click()
  await expect(option("Other foods")).toHaveCount(1)
})
