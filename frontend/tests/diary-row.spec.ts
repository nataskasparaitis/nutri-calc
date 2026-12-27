import { test, expect, type Locator } from "@playwright/test"
import { isolated, register, bread } from "./helpers"

test.beforeEach(async ({ page }) => {
  await isolated(page)
  await page.goto("/foods?date=2026-03-29&meal=lunch")
  await register(page)
  await bread(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await expect(page.locator("a.log")).toContainText("Ruginė")
})

async function swipe(row: Locator, dx: number) {
  await row.scrollIntoViewIfNeeded()
  await row.evaluate((element, distance) => {
    const box = element.getBoundingClientRect()
    const touch = (x: number) =>
      new Touch({ identifier: 1, target: element, clientX: x, clientY: box.top + 25 })
    const start = touch(box.left + 150),
      end = touch(box.left + 150 + distance)
    element.dispatchEvent(new TouchEvent("touchstart", { bubbles: true, touches: [start] }))
    element.dispatchEvent(new TouchEvent("touchend", { bubbles: true, changedTouches: [end] }))
  }, dx)
}

test("row controls support hover, focus and swipe, and always confirm removal", async ({
  page,
  isMobile,
  browserName,
}) => {
  const row = page.locator("a.log")
  const remove = page.getByRole("button", { name: /Remove Ruginė.* from diary/ })
  if (!isMobile) await page.mouse.move(0, 0)
  await expect(remove).toHaveCSS("opacity", "0")
  if (isMobile) {
    if (browserName === "webkit") {
      // WebKit does not expose a Touch constructor to synthetic events.
      await row.tap()
      await expect(page.getByRole("button", { name: "Remove entry" })).toBeVisible()
      await page.getByRole("link", { name: "Back to diary" }).click()
      await row.focus()
      await page.keyboard.press("Tab")
    } else {
      await swipe(row, -75)
      await expect(remove).toHaveCSS("opacity", "1")
      await swipe(row, 75)
      await expect(remove).toHaveCSS("opacity", "0")
      await swipe(row, -75)
    }
  } else {
    const before = await row.boundingBox()
    await row.hover()
    await expect(row.locator(".edit-icon")).toHaveCSS("opacity", "1")
    expect(await row.boundingBox()).toEqual(before)
    await page.mouse.move(0, 0)
    await row.focus()
    await page.keyboard.press("Tab")
    await expect(remove).toBeFocused()
  }
  await expect(remove).toHaveCSS("opacity", "1")
  if (browserName === "webkit") {
    await expect(remove).toBeFocused()
    await page.keyboard.press("Enter")
  } else await remove.click()
  const dialog = page.getByRole("dialog")
  await expect(dialog).toContainText("100 g · Lunch")
  await dialog.getByText("Cancel").click()
  await expect(row).toBeVisible()
  if (!isMobile) await row.hover()
  if (isMobile && browserName === "webkit") {
    await row.focus()
    await page.keyboard.press("Tab")
  }
  if (browserName === "webkit") {
    await expect(remove).toBeFocused()
    await page.keyboard.press("Enter")
  } else await remove.click()
  await dialog.getByRole("button", { name: "Remove", exact: true }).click()
  await expect(row).toHaveCount(0)
  await expect(page.getByText("0 logged")).toBeVisible()
  await expect(page.getByText(/logged · 100 g/)).toHaveCount(0)
  await page.reload()
  await expect(page.getByText("0 logged")).toBeVisible()
})

test("an uncertain deletion checks the diary before another attempt", async ({ page }) => {
  const row = page.locator("a.log")
  let count = 0
  await page.route("**/food_log_entries/*", (r) => {
    if (r.request().method() !== "DELETE") return r.continue()
    count++
    return r.abort()
  })
  await page.getByRole("button", { name: /Remove Ruginė/ }).press("Enter")
  await page.getByRole("button", { name: "Remove", exact: true }).click()
  await page.getByRole("button", { name: "Refresh diary" }).click()
  await expect(row).toBeVisible()
  expect(count).toBe(1)
})
