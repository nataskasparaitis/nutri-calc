import { test, expect } from "@playwright/test"
import { isolated, register } from "./helpers"
import { randomUUID } from "node:crypto"
test("password recovery keeps tokens out of URLs and handles invalid tokens and throttling", async ({
  page,
}) => {
  await isolated(page)
  const token = randomUUID()
  let attempts = 0
  await page.route("**/password_resets", (route) => {
    const request = route.request()
    if (request.method() === "POST") return route.fulfill({ status: 202 })
    if (!request.postDataJSON().token || !request.postDataJSON().password) return route.abort()
    attempts++
    return route.fulfill({ status: attempts === 1 ? 400 : attempts === 2 ? 429 : 204 })
  })
  await page.goto("/")
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await expect(
    page.locator("form").getByRole("button", { name: "Forgot password?" }),
  ).toHaveAttribute("type", "button")
  await btn("Forgot password?").click()
  await page.getByLabel("Email").fill("unknown@example.test")
  await btn("Send reset email").click()
  await expect(page.getByText(/If the email matches an account/)).toBeVisible()
  await page.getByLabel("Reset token").fill(token)
  await page.getByLabel("New password").fill("weak")
  const save = btn("Save new password")
  await save.click()
  expect(attempts).toBe(0)
  await page.getByLabel("New password").fill(randomUUID())
  await save.click()
  await expect(page.getByText(/invalid, expired or already used/)).toBeVisible()
  await save.click()
  await expect(page.getByText(/Too many attempts/)).toBeVisible()
  await save.click()
  await expect(page.getByText(/All sessions have ended/)).toBeVisible()
  expect(
    await page.evaluate(
      (t) =>
        [location.href, JSON.stringify(localStorage), JSON.stringify(sessionStorage)].some((x) =>
          x.includes(t),
        ),
      token,
    ),
  ).toBe(false)
  await btn("Return to sign in").click()
  await expect(btn("Sign in")).toBeVisible()
})

test("unknown and restricted routes lead back to the same diary date", async ({ page }) => {
  await isolated(page)
  await page.goto("/missing?date=2025-03-30")
  await register(page)
  for (const path of ["missing", "catalog", "imports/1", "price-checks"]) {
    await page.goto("/" + path + "?date=2025-03-30")
    await expect(page.getByRole("heading", { level: 1, name: "Page not found" })).toBeVisible()
    await expect(page.getByRole("link", { name: "Go to diary" })).toHaveAttribute(
      "href",
      "/?date=2025-03-30",
    )
  }
  await page.getByRole("link", { name: "Go to diary" }).click()
  await expect(page.getByRole("link", { name: "Diary", exact: true })).toHaveAttribute(
    "aria-current",
    "page",
  )
})

test("an uncertain login can check the session without posting twice", async ({ page }) => {
  await isolated(page)
  let attempts = 0
  await page.route("**/api/v1/session", (route) => {
    if (route.request().method() !== "POST") return route.continue()
    attempts++
    return route.abort()
  })
  await page.goto("/")
  await page.getByLabel("Email").fill("person@example.test")
  await page.getByLabel("Password", { exact: true }).fill(randomUUID())
  await page.getByRole("button", { name: "Sign in", exact: true }).click()
  await page.getByRole("button", { name: "Check sign-in status" }).click()
  await expect(page.getByRole("button", { name: "Sign in", exact: true })).toBeVisible()
  expect(attempts).toBe(1)
})
