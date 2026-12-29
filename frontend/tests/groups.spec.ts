import { test, expect } from "@playwright/test"
import { isolated, login, register } from "./helpers"
const group = { id: 1, name: "Fresh chicken breast", unit: "kg" }
const chicken = { id: 7, name: "Viščiukų krūtinėlių filė", package_weight_grams: 500 }
const member = { brand: "Rimi", review: "Skinless, raw", item: chicken }
test("admin alternative groups check units, review preparation and remove candidates", async ({
  page,
}) => {
  await isolated(page)
  const pagination = { total_pages: 1, total_entries: 1, current_page: 1, per_page: 20 }
  const cart = [{ ...member, item: { ...chicken, id: 8, package_weight_grams: 900 } }]
  await page.route("**/alternative_groups?*", (r) =>
    r.fulfill({ json: { groups: [group], pagination } }),
  )
  await page.route("**/alternative_groups/1?*", (r) =>
    r.fulfill({ json: { members: cart, pagination } }),
  )
  await page.route("**/items?*", (r) =>
    r.fulfill({
      json: { items: [chicken, { id: 5, name: "Milk", package_volume_ml: 500 }], pagination },
    }),
  )
  await page.route("**/alternative_groups/1/add", (r) => {
    expect(r.request().postDataJSON()).toEqual({
      brand: member.brand,
      review: member.review,
      item_id: 7,
    })
    cart.push(member)
    return r.fulfill({ json: {} })
  })
  await page.route("**/alternative_groups/1/items/7", (r) => {
    cart.pop()
    return r.fulfill({ status: 204 })
  })
  await page.goto("/prices")
  await login(page)
  await page.getByText("Manage alternatives").click()
  await page.getByRole("combobox", { name: "Comparable group" }).selectOption("1")
  await expect(page.getByText(/900 g/)).toBeVisible()
  await page.getByText("Add substitute").click()
  await page.getByText("Milk", { exact: true }).click()
  await expect(page.getByText(/Cannot compare/)).toBeVisible()
  await page.getByText("Change candidate").click()
  await page.getByText(chicken.name, { exact: true }).click()
  await page.getByLabel("Brand").fill(member.brand)
  await page.getByLabel("Variant and preparation").fill(member.review)
  await page.getByText("Confirm substitute").click()
  await expect(page.getByText("Remove from group")).toHaveCount(2)
  const added = page.getByRole("group", { name: chicken.name + " · 500 g", exact: true })
  await expect(added).toContainText(chicken.name + " · 500 g")
  await added.getByRole("button", { name: "Remove from group" }).click()
  await page.getByText("Confirm removal").click()
  await expect(page.getByText(/500 g/)).toHaveCount(0)
  await expect(page.getByText(/900 g/)).toBeVisible()
})
test("shopper cannot edit alternative groups", async ({ page }) => {
  await isolated(page)
  await page.goto("/prices")
  await register(page)
  await expect(page.getByRole("heading", { name: "Stores & offers" })).toBeVisible()
  await expect(page.getByText("Manage alternatives")).toHaveCount(0)
})
