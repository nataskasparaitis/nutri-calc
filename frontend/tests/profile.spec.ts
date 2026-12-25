import { test, expect } from "@playwright/test"
import { randomUUID } from "node:crypto"
import { isolated, register, login, user } from "./helpers"

test("profile submits only changed fields and protects credentials across sessions", async ({
  page,
  browser,
}) => {
  await isolated(page)
  await page.goto("/account")
  const original = await register(page)
  const other = await browser.newPage()
  try {
    await isolated(other)
    await other.goto(new URL("/account", page.url()).href)
    await login(other, original)
    const btn = (name: string) => page.getByRole("button", { name, exact: true })
    const edit = btn("Edit profile")
    await edit.click()
    const second = user()
    await page.getByLabel("Nickname").fill(second.nickname)
    await expect(page.getByLabel("Current password")).toHaveCount(0)
    await btn("Close").click()
    await btn("Cancel").click()
    const request = page.waitForRequest((r) => r.method() === "PATCH")
    await btn("Save profile").click()
    expect(Object.keys((await request).postDataJSON())).toEqual(["nickname"])
    await expect(page.getByRole("heading", { name: second.nickname })).toBeVisible()
    await edit.click()
    await page.getByLabel("Email").fill(second.email)
    const current = page.getByLabel("Current password")
    await current.fill(randomUUID())
    await btn("Save profile").click()
    await expect(page.getByText(/Check your current password/)).toBeVisible()
    await current.fill(original.password)
    await page.getByLabel("New password (optional)").fill(second.password)
    await btn("Save profile").click()
    await expect(page.getByText(second.email)).toBeVisible()
    await page.reload()
    await expect(page.getByText(second.email)).toBeVisible()
    await other.reload()
    await expect(other.getByRole("button", { name: "Sign in", exact: true })).toBeVisible()
    await login(other, second)
  } finally {
    await other.close()
  }
})

test("devices distinguish another session and signing out everywhere across tabs", async ({
  page,
  browser,
}) => {
  await isolated(page)
  await page.goto("/account")
  const account = await register(page)
  const tab = await page.context().newPage()
  const other = await browser.newPage()
  try {
    for (const p of [tab, other]) {
      await isolated(p)
      await p.goto(new URL("/account", page.url()).href)
    }
    await login(other, account)
    const btn = (name: string) => page.getByRole("button", { name, exact: true })
    await btn("Manage sessions").click()
    await expect(page.getByText("This session", { exact: true })).toBeVisible()
    await btn("End session").click()
    await btn("Cancel").click()
    await btn("End session").click()
    await btn("Confirm").click()
    await expect(btn("End session")).toHaveCount(0)
    await other.reload()
    await login(other, account)
    await btn("End all sessions").click()
    await btn("Confirm").click()
    // The other browser has a separate cookie jar. Refresh it only after revocation completes.
    await expect(btn("Sign in")).toBeVisible()
    await other.reload()
    for (const p of [tab, other])
      await expect(p.getByRole("button", { name: "Sign in", exact: true })).toBeVisible()
  } finally {
    await tab.close()
    await other.close()
  }
})

test("account export and deletion only affect the disposable account after confirmation", async ({
  page,
}) => {
  await isolated(page)
  await page.goto("/account")
  const account = await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  const exported = page.waitForEvent("download")
  await btn("Download my data").click()
  const file = await exported
  expect(file.suggestedFilename()).toBe("nutri-calc.json")
  const stream = await file.createReadStream()
  let text = ""
  for await (const part of stream) text += part
  expect(JSON.parse(text).export.profile.email).toBe(account.email)
  expect(/password|session_id/.test(text)).toBe(false)
  await file.delete()
  await btn("Delete account").click()
  await btn("Cancel").click()
  await btn("Delete account").click()
  await page.route(
    "**/users/*",
    (route) => (route.request().method() === "DELETE" ? route.abort() : route.continue()),
    { times: 1 },
  )
  await btn("Permanently delete").click()
  await btn("Check account status").click()
  await expect(page.getByText(/still active/)).toBeVisible()
  await btn("Permanently delete").click()
  await expect(btn("Sign in")).toBeVisible()
  await page.goBack()
  await page.goto("/account")
  await expect(btn("Sign in")).toBeVisible()
  await expect(page.getByText(account.email)).toHaveCount(0)
})

test("lost profile confirmation offers a read instead of a second save", async ({ page }) => {
  await isolated(page)
  await page.goto("/account")
  const original = await register(page)
  let writes = 0
  await page.route("**/api/v1/users/*", (route) => {
    if (route.request().method() !== "PATCH") return route.continue()
    writes++
    return route.abort()
  })
  await page.getByText("Edit profile").click()
  await page.getByLabel("Nickname").fill("Updated")
  await page.getByText("Save profile").click()
  await expect(page.getByText("Save profile")).toBeDisabled()
  await page.getByText("Reload profile and discard draft").click()
  await expect(page.getByRole("heading", { name: original.nickname })).toBeVisible()
  expect(writes).toBe(1)
})
