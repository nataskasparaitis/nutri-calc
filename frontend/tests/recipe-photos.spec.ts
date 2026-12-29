import { expect, test, type Locator } from "@playwright/test"
import { isolated, login, register } from "./helpers"

test.beforeEach(async ({ page }) => {
  await isolated(page)
  await page.route("https://images.invalid/photos/**", (route) =>
    route.fulfill({
      contentType: "image/svg+xml",
      body: '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="160"><rect width="120" height="160" fill="blue"/></svg>',
    }),
  )
  await page.goto("/recipes?date=2025-04-10")
})

async function photoWidth(container: Locator) {
  const photo = container.locator(".recipe-photo")
  await expect(photo).toBeVisible()
  return photo.evaluate((node) => node.getBoundingClientRect().width)
}

async function checkRecipeHeading(heading: Locator, mobile: boolean) {
  const log = heading.getByRole("link", { name: "Log portion" })
  await expect(log).toBeInViewport()
  await heading.evaluate(() => document.fonts.ready)
  const photo = await heading.locator(".recipe-photo").boundingBox()
  const name = await heading.getByRole("heading", { level: 1 }).boundingBox()
  const heart = await heading.getByRole("button", { name: "Favorite recipe" }).boundingBox()
  const action = await log.boundingBox()
  if (!photo || !name || !heart || !action) throw new Error("Missing recipe header")

  expect(name.y).toBeGreaterThan(photo.y + photo.height)
  expect(heart.x).toBeGreaterThan(photo.x + photo.width / 2)
  expect(heart.y + heart.height).toBeLessThan(photo.y + photo.height)
  if (mobile) {
    expect(action.y).toBeGreaterThan(name.y + name.height)
    expect(action.width).toBeCloseTo(photo.width, 0)
  } else {
    expect(action.x).toBeGreaterThan(name.x + name.width)
    expect(action.y + action.height / 2).toBeCloseTo(name.y + name.height / 2, 0)
  }
}

test("owners can set and clear the photo in their library and see the same result in the diary", async ({
  page,
  isMobile,
}, info) => {
  await login(page)
  const name = "Apkepas " + info.project.name
  const card = page.getByRole("article").filter({ hasText: name })
  const cover = "https://images.invalid/photos/cover.svg"
  const images = card.locator("img")
  const entry = page.getByRole("link", { name: new RegExp(name) })
  await expect(images).toHaveCount(4)
  const addPhoto = card.getByRole("button", { name: "Add photo for " + name })
  const editPhoto = card.getByRole("button", { name: "Edit photo for " + name })
  await expect(addPhoto).toHaveText("Add photo")
  await addPhoto.click()
  const preview = page.getByRole("dialog").locator(".recipe-photo img")
  await expect(preview).toHaveCount(4)
  const input = page.getByLabel("Image URL")
  const save = page.getByRole("button", { name: "Save photo" })
  await input.fill("http://images.invalid/insecure")
  await save.click()
  await expect(input).toHaveAttribute("aria-invalid", "true")
  await input.fill(cover)
  await input.press("Tab")
  await expect(preview).toHaveAttribute("src", cover)
  await save.click()
  await expect(images).toHaveCount(1)
  await expect(editPhoto).toHaveText("Edit photo")
  await expect(addPhoto).toHaveCount(0)
  await page.reload()
  await expect(images).toHaveAttribute("src", cover)
  await images.scrollIntoViewIfNeeded()
  await expect(images).toHaveJSProperty("naturalWidth", 120)
  await expect(images).toHaveAttribute("referrerpolicy", "no-referrer")
  await card.getByRole("link").click()
  const heading = page.locator(".recipe-heading")
  await expect(heading.locator("img")).toHaveAttribute("src", cover)
  expect(await photoWidth(heading)).toBeGreaterThan(250)
  await checkRecipeHeading(heading, isMobile)
  await page.getByRole("link", { name: "Diary", exact: true }).click()
  await expect(entry.locator("img")).toHaveAttribute("src", cover)
  const row = page.locator(".diary-row").filter({ hasText: name })
  expect(await photoWidth(row)).toBeLessThanOrEqual(80)
  await row.getByRole("link", { name: "Edit portion" }).press("Enter")
  expect(await photoWidth(page.locator(".entry-heading"))).toBeGreaterThanOrEqual(110)
  await page.getByRole("link", { name: "Recipes", exact: true }).click()
  await editPhoto.click()
  await page.getByRole("button", { name: "Clear URL" }).click()
  await expect(preview).toHaveCount(4)
  await save.click()
  await expect(images).toHaveCount(4)
  await expect(addPhoto).toBeVisible()
  await expect(editPhoto).toHaveCount(0)
  await page.getByRole("link", { name: "Diary", exact: true }).click()
  await expect(entry.locator("img")).toHaveCount(4)
})

test("the recipe picker, logging form and details share the ingredient collage", async ({
  page,
  isMobile,
}, info) => {
  await login(page)
  await page.goto("/recipes?log=1&meal=lunch")
  const pick = page.getByRole("link", { name: "Apkepas " + info.project.name, exact: true })
  await expect(pick.locator("img")).toHaveCount(4)
  expect(await photoWidth(pick)).toBeGreaterThan(140)
  await pick.click()
  const logging = page.locator(".recipe-log-heading")
  await expect(logging.locator("img")).toHaveCount(4)
  const width = await photoWidth(logging)
  expect(width).toBeGreaterThanOrEqual(110)
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
  await page.getByRole("link", { name: "Manage recipe" }).click()
  const heading = page.locator(".recipe-heading")
  await expect(heading.locator("img")).toHaveCount(4)
  expect(await photoWidth(heading)).toBeGreaterThan(width)
  await checkRecipeHeading(heading, isMobile)
  const rows = await heading
    .locator("img")
    .evaluateAll((images) => images.map((image) => image.getBoundingClientRect().top))
  expect(new Set(rows).size).toBe(isMobile ? 2 : 1)
  await heading.getByRole("link", { name: "Log portion" }).click()
  await expect(page.getByLabel("Meal", { exact: true })).toHaveValue("lunch")
})

test("a shared cover can fail without moving the title or sign-in link on a small phone", async ({
  page,
}) => {
  const recipe = {
    id: 700,
    name: "Aviečių ir varškės apkepas",
    image_url: "https://images.invalid/photos/pudding.svg",
    ingredients: [],
    total: {},
  }
  await page.route("**/public_recipes/700", (r) => r.fulfill({ json: { recipe } }))
  await page.setViewportSize({ width: 320, height: 640 })
  await page.goto("/public/recipes/700")
  const heading = page.locator(".recipe-heading")
  expect(await photoWidth(heading)).toBeGreaterThan(240)
  const title = page.getByRole("heading", { name: recipe.name })
  const signIn = page.getByRole("link", { name: "Sign in to favorite" })
  await expect(signIn).toBeInViewport()
  await page.evaluate(() => document.fonts.ready)
  const positions = () => Promise.all([title.boundingBox(), signIn.boundingBox()])
  const before = await positions()
  await heading.locator("img").dispatchEvent("error")
  await expect(heading.locator(".recipe-photo svg")).toBeVisible()
  expect(await positions()).toEqual(before)
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})

test("a missing photo leaves the full row for the title at large text sizes", async ({ page }) => {
  const recipe = { id: 701, name: "Žuvipirščiai", ingredients: [], total: {} }
  await page.route("**/public_recipes/701", (r) => r.fulfill({ json: { recipe } }))
  await page.setViewportSize({ width: 320, height: 640 })
  await page.goto("/public/recipes/701")
  const heading = page.locator(".recipe-heading")
  await expect(heading.locator(".recipe-photo.no-photo")).toBeVisible()
  await page.evaluate(() => {
    document.documentElement.style.fontSize = "200%"
  })
  const title = await heading.getByRole("heading", { name: recipe.name }).boundingBox()
  const frame = await heading.boundingBox()
  if (!title || !frame) throw new Error("Missing recipe title")
  expect(title.width).toBeCloseTo(frame.width, 0)
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})

test("a new account sees an empty library and no other account's edit controls", async ({
  page,
}) => {
  await register(page)
  await expect(page.getByText("No recipes yet")).toBeVisible()
  await expect(page.getByRole("article")).toHaveCount(0)
})
