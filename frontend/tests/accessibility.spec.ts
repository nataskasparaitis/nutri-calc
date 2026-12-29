import AxeBuilder from "@axe-core/playwright"
import { expect, test, type Page, type Locator } from "@playwright/test"
import { admin, bread, login, isolated, oats, register } from "./helpers"

async function audit(page: Page) {
  await page.evaluate(() => document.fonts.ready)
  const report = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze()
  expect.soft(report.violations.map((v) => [v.id, v.nodes.map((n) => n.target)])).toEqual([])
  await fits(page)
}
async function fits(page: Page) {
  const excess = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth)
  expect.soft(excess, page.url().split("?")[0]).toBeLessThanOrEqual(1)
}
test.beforeEach(async ({ page }) => {
  await isolated(page)
  await page.emulateMedia({ reducedMotion: "reduce" })
})
test("accessible signed-out, empty, editing and error states", async ({ page }) => {
  await page.goto("/")
  await page.getByLabel("Email").waitFor()
  await audit(page)
  await register(page)
  await expect(page.getByText("0 logged")).toBeVisible()
  await audit(page)
  await page.getByRole("link", { name: "Add food to Lunch" }).click()
  await expect(page.getByRole("button", { name: /^Favorite food\b/ }).first()).toBeEnabled()
  await audit(page)
  await bread(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await page.getByLabel("Weight (g)", { exact: true }).waitFor()
  await audit(page)
  await page.getByLabel("Weight (g)", { exact: true }).fill("40")
  await page.getByRole("button", { name: "Save to diary" }).click()
  const row = page.getByRole("link", { name: /Ruginė/ })
  await row.waitFor()
  await audit(page)
  await page.getByRole("link", { name: "Edit portion", exact: true }).press("Enter")
  const remove = page.getByRole("button", { name: "Remove entry" })
  await remove.click()
  await audit(page)
  await page.keyboard.press("Escape")
  await expect(remove).toBeFocused()
  await page.route("**/nutrition/daily?*", (route) =>
    route.fulfill({ status: 500, body: "Unavailable" }),
  )
  await page.goto("/")
  await page.getByRole("alert").waitFor()
  await audit(page)
})
test("layout regression matrix", async ({ page }, info) => {
  test.setTimeout(80000)
  await page.goto("/?date=2025-03-30")
  await login(page)
  await page.getByText("125 logged").waitFor()
  await page.getByText("Daily nutrition").waitFor()
  const widths = info.project.name === "phone" ? [320, 390, 768] : [320, 390, 768, 1024, 1440]
  for (const width of widths) {
    for (const height of [Math.round(width * 1.25), Math.round(width * 0.65)]) {
      await page.setViewportSize({ width, height })
      await fits(page)
      const summary = await page.locator(".summary").boundingBox()
      const meals = await page.locator(".meals").boundingBox()
      if (!summary || !meals) throw Error("Missing diary columns")
      if (width >= 1024) expect(meals.x).toBeGreaterThan(summary.x + summary.width)
      else expect(meals.y).toBeGreaterThan(summary.y + summary.height)
      const box = await page.getByRole("link", { name: "Log food", exact: true }).boundingBox()
      expect(box?.height).toBeGreaterThanOrEqual(44)
    }
  }
  await page.setViewportSize({ width: 720, height: 450 })
  await page.addStyleTag({ content: "html{font-size:200% !important}" })
  await fits(page)
  await page.goto("/foods")
  await page.getByLabel("Search foods").fill("Šokoladas")
  await page.getByRole("button", { name: /Šokoladas/ }).waitFor()
  for (const width of widths) {
    await page.setViewportSize({ width, height: 420 })
    await fits(page)
  }
  await page.setViewportSize({ width: 320, height: 350 })
  await page.getByRole("button", { name: /Šokoladas/ }).click()
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  await page.getByLabel("Weight (g)", { exact: true }).focus()
  await expect(page.getByLabel("Weight (g)", { exact: true })).toBeInViewport()
  await fits(page)
})
test("main navigation stays centered when the Diary action disappears", async ({ page }, info) => {
  await page.goto("/")
  if (info.project.name === "desktop") await login(page)
  else await register(page)
  const nav = page.getByRole("navigation", { name: "Main" })
  await page.evaluate(() => document.fonts.ready)
  for (const width of [993, 1440]) {
    await page.setViewportSize({ width, height: 800 })
    for (const link of await nav.getByRole("link").all()) {
      await link.click()
      await expect(link).toHaveAttribute("aria-current", "page")
      const offset = await nav.evaluate((element) => {
        const tabs = element.getBoundingClientRect()
        const header = element.closest("header")!.getBoundingClientRect()
        return {
          x: Math.abs(tabs.left - header.left + (tabs.width - header.width) / 2),
          y: Math.abs(tabs.top - header.top + (tabs.height - header.height) / 2),
        }
      })
      expect(offset.x).toBeLessThanOrEqual(1)
      expect(offset.y).toBeLessThanOrEqual(1)
    }
  }
})
async function tabTo(page: Page, target: Locator) {
  await target.waitFor()
  for (let i = 0; i < 35; i++) {
    if (await target.evaluate((node) => document.activeElement === node)) return
    await page.keyboard.press("Tab")
  }
  throw Error("Target did not receive focus in 35 Tabs")
}
test("keyboard-only sign in to a saved portion", async ({ page }) => {
  await page.goto("/")
  await tabTo(page, page.getByLabel("Email"))
  await page.keyboard.type(admin.email)
  await page.keyboard.press("Tab")
  await page.keyboard.type(admin.password)
  await page.keyboard.press("Enter")
  await page.getByText("Daily nutrition").waitFor()
  await tabTo(page, page.getByRole("link", { name: "Log food", exact: true }))
  await page.keyboard.press("Enter")
  await tabTo(page, page.getByLabel("Search foods"))
  await page.keyboard.type("Rugin")
  await expect(page.getByLabel("Search foods")).toHaveValue("Rugin")
  await tabTo(page, page.getByRole("button", { name: /Ruginė/ }))
  await page.keyboard.press("Enter")
  await tabTo(page, page.getByRole("button", { name: "Log food", exact: true }))
  await page.keyboard.press("Enter")
  await tabTo(page, page.getByLabel("Weight (g)", { exact: true }))
  await page.keyboard.press("ControlOrMeta+A")
  await page.keyboard.type("15")
  await page.keyboard.press("Enter")
  await expect(page.getByText(/logged · 15 g/)).toBeVisible()
})

test("loading reserves an announced status and no private diary", async ({ page }) => {
  let finish!: () => void
  const waiting = new Promise<void>((resolve) => {
    finish = resolve
  })
  await page.route("**/api/v1/session", async (route) => {
    await waiting
    await route.fulfill({ status: 401, json: {} })
  })
  await page.goto("/")
  await expect(page.getByRole("status")).toContainText("Opening")
  await expect(page.getByRole("navigation")).toHaveCount(0)
  await fits(page)
  finish()
  await expect(page.getByLabel("Email")).toBeVisible()
})

test("pack controls remain usable on a small phone and with enlarged text", async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 568 })
  await page.goto("/foods")
  await register(page)
  await oats(page)
  await page.getByRole("button", { name: "Log food", exact: true }).click()
  const half = page.getByRole("button", { name: "Half pack, 375 g" })
  await expect(half).toBeVisible()
  await audit(page)
  const log = page.getByRole("button", { name: "Save to diary", exact: true })
  const nav = await page.getByRole("navigation").boundingBox()
  const button = await log.boundingBox()
  if (!button || !nav) throw new Error("Missing logging controls")
  expect(button.y + button.height).toBeLessThanOrEqual(nav.y)
  await page.evaluate(() => {
    document.documentElement.style.fontSize = "200%"
  })
  await fits(page)
  await half.focus()
  await page.keyboard.press("Space")
  await expect(page.getByLabel("Weight (g)", { exact: true })).toHaveValue("375")
})

for (const admin of [false, true])
  test(
    "logging a portion fits above navigation for " + (admin ? "admins" : "members"),
    async ({ page }) => {
      await page.goto("/foods")
      if (admin) await login(page)
      else await register(page)
      await bread(page)
      await page.getByRole("button", { name: "Log food", exact: true }).click()
      const log = page.getByRole("button", { name: "Save to diary", exact: true })
      await expect(log).toBeVisible()
      await page.evaluate(() => document.fonts.ready)
      for (const [width, height] of [
        [320, 568],
        [375, 667],
        [390, 844],
        [1440, 900],
      ] as const) {
        await page.setViewportSize({ width, height })
        await fits(page)
        await page.evaluate(() => window.scrollTo(0, 0))
        const button = await log.boundingBox()
        const nav = await page.getByRole("navigation").boundingBox()
        if (!button || !nav) throw new Error("Missing logging controls")
        expect(button.y + button.height).toBeLessThanOrEqual(width < 992 ? nav.y : height)
      }
      await expect(page.getByRole("button", { name: "Manage", exact: true })).toHaveCount(
        admin ? 1 : 0,
      )
      await page.setViewportSize({ width: 320, height: 568 })
      await page.evaluate(() => {
        document.documentElement.style.fontSize = "200%"
      })
      await fits(page)
      await log.scrollIntoViewIfNeeded()
      await expect(log).toBeInViewport()
    },
  )

test("recipe gallery and photo editor fit small screens and support keyboard dismissal", async ({
  page,
}) => {
  await page.goto("/recipes?date=2025-04-10&page=2")
  await login(page)
  await page.getByRole("button", { name: "Previous" }).click()
  await expect(page).toHaveURL("/recipes?date=2025-04-10")
  const button = page.getByRole("button", { name: /photo for Apkepas desktop/ })
  await button.waitFor()
  await page.setViewportSize({ width: 320, height: 568 })
  await audit(page)
  await button.focus()
  await page.keyboard.press("Enter")
  await page.getByRole("dialog").waitFor()
  await audit(page)
  await page.keyboard.press("Escape")
  await expect(button).toBeFocused()
})

const screens = [
  ["/progress?from=2025-03-29&to=2025-03-30", "Progress"],
  ["/account", "Account"],
  ["/groceries", "Grocery lists"],
  ["/recipes/popular", "Recipes"],
  ["/prices", "Stores & offers"],
  ["/imports", "Import preview"],
  ["/catalog", "Catalog dashboard"],
  ["/price-checks", "Price checks"],
  ["/foods/new", "Create food"],
] as const
test("release screens reflow with large text, labels and accessible charts", async ({
  page,
}, info) => {
  test.setTimeout(150000)
  await page.goto("/")
  await login(page)
  for (const [path, name] of screens) {
    await test.step(name, async () => {
      await page.goto(path)
      await page.getByRole("heading", { name, exact: true, level: 1 }).waitFor()
      if (name === "Progress") await page.getByRole("row", { name: /Energy/ }).waitFor()
      await audit(page)
      for (const w of info.project.name === "phone"
        ? [320, 390, 768]
        : [320, 390, 768, 1024, 1440]) {
        for (const h of [Math.round(w * 1.25), Math.round(w * 0.65)]) {
          await page.setViewportSize({ width: w, height: h })
          await fits(page)
        }
      }
      await page.setViewportSize({ width: 720, height: 450 })
      await page.addStyleTag({ content: "html{font-size:200% !important}" })
      await fits(page)
      await page.setViewportSize(info.project.use.viewport!)
    })
  }
})
test("trend chart reflows, keeps days readable and offers a keyboard table", async ({ page }) => {
  await page.goto("/progress?from=2025-03-29&to=2025-03-30")
  await login(page)
  const chart = page.locator(".bars")
  const day = page.getByRole("button", { name: /29 Mar 2025/ })
  await day.waitFor()
  for (const width of [320, 390, 768, 1024, 1440]) {
    await page.setViewportSize({ width, height: 800 })
    const size = await day.boundingBox()
    expect(size?.width).toBeGreaterThanOrEqual(44)
    const box = await chart.boundingBox()
    expect(box!.x + box!.width).toBeLessThanOrEqual(width)
  }
  await day.focus()
  await page.keyboard.press("Enter")
  await expect(page.getByText("Open diary")).toBeVisible()
  await page.getByText("Show table").press("Enter")
  await expect(page.getByRole("link", { name: "2025-03-30" })).toBeVisible()
  await audit(page)
})
test("public catalog and label stay accessible at narrow widths", async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 680 })
  await page.goto("/foods?search=rugine")
  const food = page.getByRole("button", { name: /Ruginė/ })
  await expect(food).toBeVisible()
  await audit(page)
  await food.click()
  await expect(page.getByRole("heading", { name: "Nutrition per 100 g" })).toBeVisible()
  await audit(page)
})
