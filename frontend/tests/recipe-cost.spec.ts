import { test, expect, type Page } from "@playwright/test"
import { isolated, login } from "./helpers"
const stores = [
  ["Barbora", "Vilnius"],
  ["Lidl", "Vilnius"],
  ["Maxima", "Vilnius"],
  ["Rimi", "Kaunas"],
  ["Rimi", "Vilnius"],
].map(([retailer = "", area = ""], i) => {
  const deals = ["Maxima", "Lidl"].includes(retailer)
  return {
    id: i + 1,
    source: retailer.toLowerCase(),
    retailer,
    area,
    channel: deals ? "in_store" : "online",
    coverage: deals ? "promotions" : "catalog",
    imports_available: true,
  }
})
const cost = {
  store: stores[0],
  total_cents: 600,
  subtotal_cents: 600,
  complete: true,
  missing_item_ids: [],
  ingredients: [
    {
      listing: { id: 1, original_name: "Viščiukų filė" },
      grams: 300,
      cost_cents: 500,
      quote: { packs: 1, total_cents: 833, promotion: true },
    },
    {
      listing: { id: 2, original_name: "Ruginė duona" },
      grams: 100,
      cost_cents: 100,
      quote: { packs: 1, total_cents: 500 },
    },
  ],
  portion_costs: {
    weight_grams: 400,
    requested_grams: 100,
    cents: { per_100g: 150, requested: 150, serving: 300 },
  },
}
const partial = {
  ...cost,
  store: stores[1],
  complete: false,
  subtotal_cents: 100,
  total_cents: null,
  missing_item_ids: [1],
  missing_names: { 1: "Chicken" },
  ingredients: cost.ingredients.slice(1),
}
async function setup(page: Page) {
  await isolated(page)
  await page.route("**/api/v1/stores", (r) => r.fulfill({ json: { stores } }))
  await page.route("**/recipes/1", (r) =>
    r.fulfill({
      json: {
        recipe: {
          id: 1,
          user_id: Number(r.request().url().split("/users/")[1]!.split("/")[0]),
          name: "Chicken toast",
          visibility: "private",
          ingredient_image_urls: [],
          cooked_weight_grams: 400,
        },
      },
    }),
  )
  await page.route("**/recipes/1/nutrition", (r) =>
    r.fulfill({
      json: {
        weight_grams: 400,
        per_100g: { calories: 150 },
        batch: {
          version: "saved-batch",
          cooked_weight_grams: 400,
          ingredients: [
            { item_id: 7, name: "Chicken", grams: 300, per_100g: { calories: 120 } },
            { item_id: 9, name: "Bread", grams: 100, per_100g: { calories: 240 } },
          ],
        },
        total: { calories: 600, protein: 24, carbohydrate: 9, fat: 6, salt: 1 },
      },
    }),
  )
  await page.route("**/items/1", (r) => r.abort())
  await page.route("**/recipes/1/cost?*", (r) => {
    const args = new URL(r.request().url()).searchParams
    const grams = Number(args.get("grams"))
    return r.fulfill({
      json:
        args.get("store_id") === "2"
          ? partial
          : {
              ...cost,
              portion_costs: {
                ...cost.portion_costs,
                requested_grams: grams,
                cents: { ...cost.portion_costs.cents, requested: grams * 1.5 },
              },
            },
    })
  })
  await page.goto("/recipes/1?log=1")
  await login(page)
  await page.getByText("Estimate cost").click()
}
test("recipe price follows the weighed portion and separates incomplete totals", async ({
  page,
}) => {
  await setup(page)
  const quarter = page.getByRole("button", { name: "Quarter batch, 100 g" })
  await expect(quarter).toHaveAttribute("aria-pressed", "false")
  await quarter.click()
  await expect(quarter).toHaveAttribute("aria-pressed", "true")
  await expect(page.getByText("Your 100 g · €1.50")).toBeVisible()
  await expect(page.getByText("Batch · 400 g · €6.00")).toBeVisible()
  await page.getByLabel("Portion (g)", { exact: true }).fill("200")
  await expect(page.getByText("Your 200 g · €3.00")).toBeVisible()
  await page.getByRole("button", { name: "Whole batch, 400 g" }).click()
  await expect(page.getByRole("status").filter({ hasText: "Batch · 400 g · €6.00" })).toBeVisible()
  await expect(page.getByText("Your 400 g · €6.00")).toHaveCount(0)
  await page.getByLabel("Estimate at").selectOption("2")
  await expect(page.getByText("Incomplete subtotal · €1.00")).toBeVisible()
  await expect(page.getByText(/Chicken · Price or package weight/)).toBeVisible()
  await expect(page.getByText("Your 200 g · €3.00")).toHaveCount(0)
})

test("recipe comparison keeps incomplete subtotals out of ties", async ({ page }) => {
  await setup(page)
  await page.route("**/recipes/1/costs?*", (r) =>
    r.fulfill({ json: { ranked: [cost, { ...cost, store: stores[4] }], incomplete: [partial] } }),
  )
  await page.getByText("Compare stores").click()
  await expect(page.getByText(/Joint lowest/)).toHaveCount(2)
  await page.getByText(/Vilnius · Incomplete/).click()
  await expect(page.getByText("Incomplete subtotal · €1.00")).toBeVisible()
  await page.getByText(/Barbora · online · Vilnius · €6.00/).click()
  await expect(
    page.locator("details[open]").filter({ hasText: "Barbora" }).getByText("Batch · 400 g · €6.00"),
  ).toBeVisible()
  await page.getByText("One store").click()
  await expect(page.getByLabel("Estimate at")).toBeVisible()
})
test("reprices the open estimate and store comparison on weight changes and reset", async ({
  page,
}) => {
  await setup(page)
  await page.getByRole("button", { name: "Quarter batch, 100 g" }).click()
  await expect(page.getByText("Your 100 g · €1.50")).toBeVisible()
  await page.route("**/recipes/1/cost?*", async (r) => {
    if (r.request().method() === "GET") return r.fallback()
    const body = r.request().postDataJSON()
    if (body.ingredient_grams[9] === 70) return r.fulfill({ status: 409, json: {} })
    return r.fulfill({
      json: {
        ...cost,
        total_cents: 560,
        ingredients: [cost.ingredients[0], { ...cost.ingredients[1], grams: 60, cost_cents: 60 }],
        portion_costs: {
          weight_grams: 400,
          requested_grams: 100,
          cents: { per_100g: 140, requested: 140 },
        },
      },
    })
  })
  await page.getByRole("button", { name: "Adjust ingredients" }).click()
  const bread = page.getByLabel("Bread (g)")
  await bread.fill("")
  await expect(page.getByText("Enter valid weights to see the estimate.")).toBeVisible()
  await expect(page.getByText("Your 100 g · €1.50")).toHaveCount(0)
  const posted = page.waitForRequest((r) => r.method() === "POST" && r.url().includes("/cost?"))
  await bread.fill("60")
  expect((await posted).postDataJSON()).toEqual({
    ingredient_grams: { 7: 300, 9: 60 },
    batch_version: "saved-batch",
    cooked_weight_grams: 400,
  })
  await expect(page.getByText("Your 100 g · €1.40")).toBeVisible()
  await expect(page.getByText("60 g used · €0.60")).toBeVisible()
  await bread.fill("70")
  await expect(page.getByText(/The ingredients changed/)).toBeVisible()
  await expect(page.getByText("Your 100 g · €1.40")).toHaveCount(0)
  await page.getByRole("button", { name: "Reset", exact: true }).click()
  await expect(page.getByText("Your 100 g · €1.50")).toBeVisible()
  await page.route("**/recipes/1/costs?*", (r) =>
    r.fulfill({ json: { ranked: [cost], incomplete: [partial] } }),
  )
  await page.getByText("Compare stores").click()
  await expect(page.getByText(/Lowest complete/)).toBeVisible()
  const comparison = page.waitForRequest(
    (r) => r.method() === "POST" && r.url().includes("/costs?"),
  )
  await bread.fill("0")
  expect((await comparison).postDataJSON().ingredient_grams).toEqual({ 7: 300, 9: 0 })
  await expect(page.getByText(/Lowest complete/)).toBeVisible()
})
