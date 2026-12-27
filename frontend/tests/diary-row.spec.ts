import { test, expect, type Locator, type Page } from "@playwright/test"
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

async function moveToDinner(page: Page, isMobile: boolean, browserName: string) {
  const row = page.locator("a.log")
  const lunch = page.locator('[data-meal="lunch"]')
  const dinner = page.locator('[data-meal="dinner"]')
  const handle = row.getByText(/Ruginė/)
  const href = await row.getAttribute("href")
  if (!href) throw Error("Missing entry link")
  await page.locator(".meals").evaluate((node) => node.scrollIntoView({ block: "start" }))
  const patch = page.waitForRequest(
    (r) => r.method() === "PATCH" && r.url().includes("/food_log_entries/"),
  )
  if (!isMobile) {
    await handle.dragTo(dinner)
  } else {
    const from = await handle.boundingBox()
    const to = await dinner.boundingBox()
    if (!from || !to) throw Error("Meal is missing")
    const start = { x: from.x + 10, y: from.y + 10 },
      end = { x: to.x + 105, y: to.y + 28 }
    const session = browserName === "chromium" ? await page.context().newCDPSession(page) : null
    async function send(
      type: "touchStart" | "touchMove" | "touchEnd",
      point: { x: number; y: number },
    ) {
      if (session) {
        await session.send("Input.dispatchTouchEvent", {
          type,
          touchPoints: type === "touchEnd" ? [] : [point],
        })
      } else {
        await row.evaluate(
          (node, { type, point }) => {
            const touch = { clientX: point.x, clientY: point.y }
            const event = new Event(type.toLowerCase(), { bubbles: true, cancelable: true })
            Object.assign(event, {
              touches: type === "touchEnd" ? [] : [touch],
              changedTouches: [touch],
            })
            node.dispatchEvent(event)
          },
          { type, point },
        )
      }
    }
    await send("touchStart", start)
    await expect(page.locator(".drag-label")).toBeVisible()
    await send("touchMove", end)
    await expect(dinner).toHaveAttribute("data-drop", "target")
    await send("touchEnd", end)
  }
  expect((await patch).postDataJSON()).toEqual({ meal: "dinner" })
  await expect(dinner.locator("a.log")).toHaveAttribute("href", href)
  await expect(dinner).toContainText("220 kcal")
  await expect(lunch).toContainText("Nothing logged")
  return { lunch, dinner }
}

test("move a portion to an empty meal and undo it without changing nutrition", async ({
  page,
  isMobile,
  browserName,
}) => {
  const { lunch } = await moveToDinner(page, isMobile, browserName)
  await page.getByRole("button", { name: "Undo", exact: true }).click()
  await expect(lunch.locator("a.log")).toContainText("100 g")
  await page.reload()
  await expect(lunch.locator("a.log")).toContainText("220 kcal")
  await expect(page.getByText("1 logged")).toBeVisible()
})

test("move notice expires without undoing dinner when the pointer is stationary", async ({
  page,
  isMobile,
  browserName,
}) => {
  const { dinner } = await moveToDinner(page, isMobile, browserName)
  const notice = page.locator(".move-notice")
  await expect(notice).toContainText("Moved to")
  await expect(notice).toHaveCount(0, { timeout: 10000 })
  await page.reload()
  await expect(dinner.locator("a.log")).toContainText("220 kcal")
})

test("cancel while dragging and recover from a failed move", async ({ page }) => {
  const row = page.locator("a.log")
  const dinner = page.locator('[data-meal="dinner"]')
  const lunch = page.locator('[data-meal="lunch"]')
  let attempts = 0
  await page.route("**/food_log_entries/*", (route) => {
    if (route.request().method() !== "PATCH") return route.continue()
    attempts++
    return route.fulfill({ status: 403, json: {} })
  })
  await page.locator(".meals").evaluate((node) => node.scrollIntoView({ block: "start" }))
  await row.hover()
  await page.mouse.down()
  await dinner.hover()
  await expect(dinner).toHaveAttribute("data-drop", "target")
  await page.keyboard.press("Escape")
  await page.mouse.up()
  await expect(page.locator(".drag-label")).toBeHidden()
  await expect(row).toBeVisible()
  await row.dragTo(lunch)
  await expect(row).toBeVisible()
  await row.dragTo(dinner)
  await expect(page.getByRole("alert")).toContainText("permission")
  await expect(lunch.locator("a.log")).toContainText("220 kcal")
  await expect(page.getByRole("button", { name: "Undo", exact: true })).toHaveCount(0)
  expect(attempts).toBe(1)
})
