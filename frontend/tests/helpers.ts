import { randomUUID } from "node:crypto"
import { expect, type Page } from "@playwright/test"
export const admin = {
  email: "admin@browser.example.test",
  password: process.env.BROWSER_PASSWORD!,
}
export const user = () => {
  const nickname = "u" + randomUUID().slice(0, 12)
  return { nickname, email: nickname + "@browser.example.test", password: randomUUID() }
}
async function openAccess(page: Page) {
  const signIn = page.getByRole("link", { name: "Sign in", exact: true })
  await page.getByLabel("Email", { exact: true }).or(signIn).first().waitFor()
  if (await signIn.isVisible()) await signIn.click()
}
export async function login(page: Page, account = admin) {
  await openAccess(page)
  await page.getByLabel("Email").fill(account.email)
  await page.getByLabel("Password", { exact: true }).fill(account.password)
  await page.getByRole("button", { name: "Sign in", exact: true }).click()
  await expect(page.getByRole("navigation")).toBeVisible()
}
export async function register(page: Page, account = user()) {
  await openAccess(page)
  await page.getByRole("button", { name: "Create an account" }).click()
  await page.getByLabel("Nickname").fill(account.nickname)
  await page.getByLabel("Email").fill(account.email)
  await page.getByLabel("Password", { exact: true }).fill(account.password)
  await page.getByRole("button", { name: "Create account" }).click()
  await expect(page.getByRole("navigation")).toBeVisible()
  return account
}
export async function logout(page: Page) {
  await page.getByRole("link", { name: "Account" }).click()
  await page.getByText("Sign out").click()
  await expect(page.getByLabel("Email")).toBeVisible()
}
export async function bread(page: Page) {
  await page.getByLabel("Search foods").fill("Ruginė duona 100%_")
  await page.getByRole("button", { name: /Ruginė/ }).click()
}
export async function oats(page: Page) {
  await page.getByLabel("Search foods").fill("Avižiniai dribsniai")
  await page.getByRole("button", { name: /Avižiniai dribsniai/ }).click()
}
export async function isolated(page: Page) {
  await page.route("**/*", (route) =>
    new URL(route.request().url()).hostname === "127.0.0.1" ? route.continue() : route.abort(),
  )
}
