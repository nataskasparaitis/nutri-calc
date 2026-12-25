import { test, expect } from "@playwright/test"
import { isolated } from "./helpers"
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
