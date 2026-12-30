import { test, expect, type Page } from "@playwright/test"
import { isolated, register, bread } from "./helpers"

test.beforeEach(async ({ page }) => {
  await isolated(page)
  await page.goto("/foods?date=2026-03-29&meal=lunch")
  await register(page)
  await bread(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await page.getByRole("button", { name: "Save to diary", exact: true }).click()
  await expect(page.locator("a.log")).toContainText("Ruginė")
})

test("row controls support hover, focus and touch, and always confirm removal", async ({
  page,
  isMobile,
}) => {
  const row = page.locator("a.log")
  const remove = page.getByRole("button", { name: /Remove Ruginė.* from diary/ })
  if (!isMobile) await page.mouse.move(0, 0)
  const pencil = page.getByRole("link", { name: "Edit portion" })
  if (isMobile) {
    await expect(remove).toHaveCSS("opacity", "1")
    await pencil.tap()
    await expect(page.getByRole("button", { name: "Remove entry" })).toBeVisible()
    await page.getByRole("link", { name: "Back to diary" }).click()
  } else {
    const before = await row.boundingBox()
    await row.hover()
    await expect(pencil).toHaveCSS("opacity", "1")
    expect(await row.boundingBox()).toEqual(before)
    await page.mouse.move(0, 0)
    await page.getByRole("link", { name: "Add food to Lunch" }).focus()
    await page.keyboard.press("Tab")
    await expect(row).toBeFocused()
    await expect(pencil).toHaveCSS("opacity", "1")
    await page.keyboard.press("Tab")
    await expect(pencil).toBeFocused()
    await page.keyboard.press("Tab")
    await expect(remove).toBeFocused()
  }
  await expect(remove).toHaveCSS("opacity", "1")
  if (isMobile) await remove.tap()
  else await page.keyboard.press("Enter")
  const dialog = page.getByRole("dialog")
  await expect(dialog).toContainText("100 g · Lunch")
  await dialog.getByText("Cancel").click()
  await expect(row).toBeVisible()
  if (isMobile) await remove.tap()
  else {
    await row.hover()
    await remove.click()
  }
  await dialog.getByRole("button", { name: "Remove", exact: true }).click()
  await expect(row).toHaveCount(0)
  await expect(page.getByText("0 logged")).toBeVisible()
  await expect(page.getByText(/logged · 100 g/)).toHaveCount(0)
  await page.reload()
  await expect(page.getByText("0 logged")).toBeVisible()
})

test("editing a copied portion again keeps the new day and sends only the changed weight", async ({
  page,
}) => {
  const edit = page.getByRole("link", { name: "Edit portion" })
  const changeDay = page.getByRole("button", { name: "Change day" })
  const date = page.getByLabel("Date", { exact: true })
  const weight = page.getByLabel("Weight (g)", { exact: true })
  const save = page.getByRole("button", { name: "Save changes" })
  const row = page.locator("a.log")
  await edit.press("Enter")
  await changeDay.click()
  await date.fill("2026-12-29")
  await weight.fill("12")
  await save.click()
  await expect(row).toContainText("12 g")
  await edit.press("Enter")
  await page.getByText("Copy portion").click()
  await page.getByLabel("Copy to").fill("2026-12-31")
  await page.getByText("Add a copy").click()
  await page.getByText("View updated day").click()
  await edit.press("Enter")
  await changeDay.click()
  await expect(date).toHaveValue("2026-12-31")
  await date.fill("2026-12-30")
  await save.click()
  await expect(page).toHaveURL(/date=2026-12-30/)
  await expect(row).toContainText("12 g")
  await edit.press("Enter")
  await expect(weight).toHaveValue("12")
  // Leave the date hidden, as in a weight-only edit.
  await weight.fill("26")
  const write = page.waitForRequest(
    (r) => r.method() === "PATCH" && r.url().includes("/food_log_entries/"),
  )
  await save.click()
  expect((await write).postDataJSON()).toEqual({ grams: 26 })
  await expect(page).toHaveURL(/date=2026-12-30/)
  await expect(row).toContainText("26 g")
  for (const [from, to] of [
    ["2026-12-30", "2026-12-31"],
    ["2026-12-31", "2026-12-30"],
  ] as const) {
    await edit.press("Enter")
    await expect(weight).toHaveValue("26")
    await changeDay.click()
    await expect(date).toHaveValue(from)
    await date.fill(to)
    await save.click()
    await expect(page).toHaveURL(new RegExp("date=" + to))
    await expect(row).toContainText("26 g")
  }
  await page.reload()
  await expect(row).toContainText("26 g")
  await edit.press("Enter")
  await expect(weight).toHaveValue("26")
  await changeDay.click()
  await expect(date).toHaveValue("2026-12-30")
  await expect(save).toBeDisabled()
  await page.goto("/?date=2026-12-29")
  await expect(row).toContainText("12 g")
})

test("dropping a diary entry back in place restores its actions", async ({ page, isMobile }) => {
  const row = page.locator('[data-meal="lunch"] a.log')
  const dinner = page.locator('[data-meal="dinner"]')
  const edit = page.getByRole("link", { name: "Edit portion" })
  const remove = page.getByRole("button", { name: /Remove Ruginė/ })

  await page.locator(".meals").evaluate((node) => node.scrollIntoView({ block: "start" }))
  await row.hover()
  await page.mouse.down()
  await dinner.hover()
  await expect(dinner).toHaveAttribute("data-drop", "target")
  await row.hover()
  await page.mouse.up()
  await expect(page.locator(".drag-label")).toBeHidden()
  await expect(edit).toHaveCSS("opacity", "1")
  await dinner.hover()
  for (const action of [edit, remove]) {
    await expect(action).toHaveCSS("opacity", isMobile ? "1" : "0")
    await expect(action).toHaveCSS("pointer-events", isMobile ? "auto" : "none")
  }
  await row.hover()
  await expect(edit).toHaveCSS("opacity", "1")
  await expect(remove).toHaveCSS("opacity", "1")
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
  await expect(dinner.locator("a.log")).toHaveAttribute(
    "href",
    href.replace("meal=lunch", "meal=dinner"),
  )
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
