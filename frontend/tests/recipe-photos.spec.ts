import { expect, test } from "@playwright/test"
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

test("owners can set and clear the photo in their library and see the same result in the diary", async ({
  page,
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
  const input = page.getByLabel("Image URL")
  const save = page.getByRole("button", { name: "Save photo" })
  await input.fill("http://images.invalid/insecure")
  await save.click()
  await expect(input).toHaveAttribute("aria-invalid", "true")
  await input.fill(cover)
  await save.click()
  await expect(images).toHaveCount(1)
  await expect(editPhoto).toHaveText("Edit photo")
  await expect(addPhoto).toHaveCount(0)
  await page.reload()
  await expect(images).toHaveAttribute("src", cover)
  await images.scrollIntoViewIfNeeded()
  await expect(images).toHaveJSProperty("naturalWidth", 120)
  await expect(images).toHaveAttribute("referrerpolicy", "no-referrer")
  await page.getByRole("link", { name: "Diary", exact: true }).click()
  await expect(entry.locator("img")).toHaveAttribute("src", cover)
  await page.getByRole("link", { name: "Recipes", exact: true }).click()
  await editPhoto.click()
  await page.getByRole("button", { name: "Clear URL" }).click()
  await save.click()
  await expect(images).toHaveCount(4)
  await expect(addPhoto).toBeVisible()
  await expect(editPhoto).toHaveCount(0)
  await page.getByRole("link", { name: "Diary", exact: true }).click()
  await expect(entry.locator("img")).toHaveCount(4)
})

test("a new account sees an empty library and no other account's edit controls", async ({
  page,
}) => {
  await register(page)
  await expect(page.getByText("No recipes yet")).toBeVisible()
  await expect(page.getByRole("article")).toHaveCount(0)
})
