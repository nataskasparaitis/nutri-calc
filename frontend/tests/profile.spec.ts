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
    await other.reload()
    for (const p of [page, tab, other])
      await expect(p.getByRole("button", { name: "Sign in", exact: true })).toBeVisible()
  } finally {
    await tab.close()
    await other.close()
  }
})
