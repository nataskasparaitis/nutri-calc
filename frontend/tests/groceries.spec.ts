import { test, expect, type Page } from "@playwright/test"
import { isolated, register, bread, oats } from "./helpers"

test("grocery list owner can create, rename and confirm deletion", async ({ page }) => {
  await isolated(page)
  await page.goto("/")
  await register(page)
  await page.getByRole("link", { name: "Grocery lists" }).click()
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("New list").click()
  const name = page.getByLabel("List name")
  await name.fill(" ")
  await expect(btn("Create list")).toBeDisabled()
  await name.fill("Lunch")
  await btn("Create list").click()
  await addItem(page, "Loaff")
  await btn("Edit Loaff").click()
  await page.getByLabel("Item name").fill("Loaf")
  await btn("Save changes").click()
  await btn("Edit Loaf").click()
  await btn("Remove from list").click()
  await expect(page.getByRole("checkbox", { name: "Loaf" })).toHaveCount(0)
  await btn("Undo").click()
  await expect(page.getByRole("checkbox", { name: "Loaf" })).toBeVisible()
  await expect(btn("Rename")).toBeHidden()
  await page.getByText("List options").click()
  await btn("Rename").click()
  const url = page.url()
  await name.fill("My list")
  await btn("Save name").click()
  await expect(page.getByRole("heading", { name: "My list" })).toBeVisible()
  await page.getByText("All grocery lists").click()
  await page.getByRole("link", { name: "My list" }).click()
  await page.getByText("List options").click()
  await btn("Delete list").click()
  await btn("Cancel").click()
  await btn("Delete list").click()
  await btn("Delete for everyone").click()
  await expect(page.getByText("No lists here yet")).toBeVisible()
  await page.goto(url)
  await expect(page.getByText("List unavailable")).toBeVisible()
})

test("list sharing by nickname supports leaving and removes revoked access", async ({
  page,
  browser,
}) => {
  await isolated(page)
  const member = await browser.newPage({ viewport: page.viewportSize() })
  try {
    await isolated(member)
    await page.goto("/groceries")
    await member.goto(page.url())
    const account = await register(member)
    await page.goto("/groceries")
    await register(page)
    const btn = (name: string) => page.getByRole("button", { name, exact: true })
    await btn("New list").click()
    await page.getByLabel("List name").fill("Family")
    await btn("Create list").click()
    await btn("Share list").click()
    const nickname = page.getByLabel("Exact nickname")
    await nickname.fill("NobodyHere")
    await btn("Send invitation").click()
    await expect(page.getByText(/No account found/)).toBeVisible()
    await nickname.fill(account.nickname)
    await btn("Send invitation").click()
    await expect(btn("Cancel invitation")).toBeVisible()
    await nickname.fill(account.nickname)
    await btn("Send invitation").click()
    await expect(page.getByText(/Already invited/)).toBeVisible()
    const url = page.url()
    await member.goto(url)
    await expect(member.getByText("List unavailable")).toBeVisible()
    await acceptInvitation(member)
    await expect(member.getByText("Delete list")).toHaveCount(0)
    await member.getByRole("button", { name: "Members", exact: true }).click()
    await member.getByRole("button", { name: "Leave list" }).click()
    await member.getByRole("button", { name: "Leave", exact: true }).click()
    await expect(member.getByText("No lists here yet")).toBeVisible()
    await page.reload()
    await btn("Share list").click()
    await nickname.fill(account.nickname)
    await btn("Send invitation").click()
    await expect(btn("Cancel invitation")).toBeVisible()
    await member.goto("/groceries")
    await member.getByRole("button", { name: "Decline" }).click()
    await expect(member.getByText("Invitations", { exact: true })).toHaveCount(0)
    await page.reload()
    await btn("Share list").click()
    await nickname.fill(account.nickname)
    await btn("Send invitation").click()
    await expect(btn("Cancel invitation")).toBeVisible()
    await acceptInvitation(member)
    await page.reload()
    await btn("Share list").click()
    await expect(btn("Remove access")).toBeVisible()
    await expect(member.getByRole("heading", { name: "Family" })).toBeVisible()
    await btn("Remove access").click()
    await btn("Remove").click()
    await expect(member.getByText("List unavailable")).toBeVisible({ timeout: 15000 })
    await expect(member.getByText("Family")).toHaveCount(0)
  } finally {
    await member.close()
  }
})

async function acceptInvitation(member: Page) {
  await member.goto("/groceries")
  await member.getByRole("button", { name: "Accept", exact: true }).click()
  await expect(member.getByRole("heading", { name: "Family" })).toBeVisible()
}
async function share(page: Page, member: Page) {
  await isolated(page)
  await isolated(member)
  await page.goto("/groceries")
  await member.goto(page.url())
  const second = await register(member)
  const owner = await register(page)
  await page.getByText("New list").click()
  await page.getByLabel("List name").fill("Family")
  await page.getByText("Create list").click()
  await page.getByText("Share list").click()
  await page.getByLabel("Exact nickname").fill(second.nickname)
  await page.getByRole("button", { name: "Send invitation", exact: true }).click()
  await expect(page.getByText("Cancel invitation")).toBeVisible()
  await page.getByRole("button", { name: "Close" }).click()
  await acceptInvitation(member)
  return owner
}
async function addItem(page: Page, name: string) {
  await page.getByLabel("New item").fill(name)
  await page.getByText("Add to list", { exact: true }).click()
  await expect(page.getByRole("checkbox", { name })).toBeVisible()
}

test("shared grocery items sync without clearing drafts and recover from failed checks", async ({
  page,
  browser,
}) => {
  const member = await browser.newPage({ viewport: page.viewportSize() })
  try {
    await share(page, member)
    await member.getByLabel("New item").fill("Bread")
    await addItem(page, "Milk")
    const milk = member.getByRole("checkbox", { name: "Milk" })
    await expect(milk).toBeVisible({ timeout: 12000 })
    await expect(member.getByLabel("New item")).toHaveValue("Bread")
    await member.getByText("Add to list").click()
    await member.route("**/grocery_items/*", (route) => route.fulfill({ status: 500 }), {
      times: 1,
    })
    await milk.click()
    await expect(member.getByText("Retry", { exact: true })).toBeVisible()
    await expect(milk).not.toBeChecked()
    await member.getByText("Retry", { exact: true }).click()
    await expect(page.getByRole("checkbox", { name: "Milk" })).toBeChecked({ timeout: 12000 })
    await expect(page.getByText("Purchased · 1")).toBeVisible()
    await expect(page.getByRole("checkbox", { name: "Bread" })).toBeVisible()
    await page.getByRole("checkbox", { name: "Milk" }).press("Space")
    await expect(page.getByText("To buy · 2")).toBeVisible()
  } finally {
    await member.close()
  }
})

test("comments on purchased groceries preserve drafts, author and check state", async ({
  page,
  browser,
}) => {
  const member = await browser.newPage({ viewport: page.viewportSize() })
  try {
    const owner = await share(page, member)
    await addItem(page, "Milk")
    await page.getByRole("checkbox", { name: "Milk" }).click()
    await expect(page.getByText("Purchased · 1")).toBeVisible()
    await member.reload()
    for (const p of [page, member])
      await p.getByRole("button", { name: "Comments on Milk" }).click()
    const note = "We already have this at home."
    const input = page.getByRole("textbox", { name: "Comment" })
    await input.fill(note)
    await page.route("**/comments", (route) => route.fulfill({ status: 500 }), { times: 1 })
    const send = page.getByText("Post comment")
    await send.click()
    await expect(page.getByRole("alert")).toBeVisible()
    await expect(input).toHaveValue(note)
    await send.click()
    await expect(member.getByRole("dialog").getByText(note)).toBeVisible({ timeout: 12000 })
    await expect(
      member.getByRole("dialog").getByText(owner.nickname, { exact: true }),
    ).toBeVisible()
    await member.getByRole("button", { name: "Close" }).click()
    await expect(member.locator(".line-comment")).toHaveText(note, { timeout: 12000 })
    await expect(member.getByRole("checkbox", { name: "Milk" })).toBeChecked()
  } finally {
    await member.close()
  }
})

test("linking groceries preserves free text and catches edits by another member", async ({
  page,
  browser,
}) => {
  const member = await browser.newPage({ viewport: page.viewportSize() })
  try {
    await share(page, member)
    await addItem(page, "Our loaf")
    await member.reload()
    for (const p of [member, page]) {
      await p.getByRole("button", { name: "Link product to Our loaf" }).click()
      await bread(p)
    }
    await page.getByLabel("Quantity").fill("1,2")
    await expect(page.getByText("Save link")).toBeDisabled()
    await page.getByLabel("Quantity").fill("2")
    await page.getByText("Save link").click()
    await expect(page.getByText(/2 packs/)).toBeVisible()
    await expect(member.getByText(/This line changed/)).toBeVisible({ timeout: 12000 })
    await member.getByText("Reload list").click()
    await member.getByRole("button", { name: "Change link for Our loaf" }).click()
    const amount = member.getByLabel("Quantity")
    await expect(amount).toHaveValue("2")
    await amount.fill("500")
    await member.getByText("Choose another product").click()
    await oats(member)
    await expect(amount).toHaveValue("")
    await expect(member.getByText("Save link")).toBeDisabled()
    await amount.fill("3")
    await member.getByText("Save link").click()
    await expect(member.getByText(/3 packs/)).toBeVisible()
    await member.getByRole("button", { name: "Change link for Our loaf" }).click()
    await member.getByText("Remove link").click()
    await expect(member.getByRole("button", { name: "Link product to Our loaf" })).toBeVisible()
    await expect(member.getByRole("checkbox", { name: "Our loaf" })).not.toBeChecked()
  } finally {
    await member.close()
  }
})

test("replacing 500 grams with a different product never saves 500 packs", async ({ page }) => {
  await isolated(page)
  await page.goto("/groceries")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("New list").click()
  await page.getByLabel("List name").fill("Weekend")
  await btn("Create list").click()
  await addItem(page, "Breakfast")
  await btn("Link product to Breakfast").click()
  await oats(page)
  const unit = page.getByRole("combobox", { name: "Unit", exact: true })
  const amount = page.getByLabel("Quantity")
  await unit.selectOption("grams")
  await amount.fill("500")
  await btn("Save link").click()
  const linked = btn("Change link for Breakfast")
  await expect(linked).toContainText("500 grams")
  await linked.click()
  await expect(amount).toHaveValue("500")
  await expect(unit).toHaveValue("grams")
  await btn("Choose another product").click()
  await bread(page)
  await expect(unit).toHaveValue("packs")
  await expect(amount).toHaveValue("")
  await expect(btn("Save link")).toBeDisabled()
  await amount.fill("2")
  await btn("Save link").click()
  await expect(linked).toContainText("2 packs")
  await page.reload()
  await expect(linked).toContainText(/Ruginė.*2 packs/)
})

test("each shopper completes only their own items and can keep using the list", async ({
  page,
  browser,
}) => {
  test.setTimeout(80000)
  const member = await browser.newPage({ viewport: page.viewportSize() })
  try {
    const owner = await share(page, member)
    await addItem(page, "Milk")
    await addItem(page, "Eggs")
    await addItem(page, "Bread")
    const check = (p: Page, name: string) => p.getByRole("checkbox", { name, exact: true })
    const complete = (p: Page) => p.getByRole("button", { name: "Complete my trip · 1" })
    await check(page, "Eggs").click()
    await expect(check(page, "Eggs")).toBeChecked()
    await expect(complete(page)).toBeEnabled()
    await member.reload()
    await expect(member.getByText("Checked by " + owner.nickname)).toBeVisible()
    await expect(complete(member)).toHaveCount(0)
    await check(member, "Milk").click()
    await expect(check(member, "Milk")).toBeChecked()
    await expect(complete(member)).toBeEnabled()
    await page.reload()
    await expect(check(page, "Milk")).toBeChecked()
    await complete(page).click()
    const history = page.getByText(owner.nickname + " bought 1 item")
    await expect(history).toBeVisible()
    await expect(check(page, "Eggs")).toHaveCount(0)
    await expect(check(page, "Milk")).toBeChecked()
    await expect(check(page, "Bread")).not.toBeChecked()
    await expect(page.getByRole("listitem").filter({ hasText: "Eggs" })).toHaveCount(0)
    await history.click()
    await expect(page.locator(".trip-row li")).toHaveText("Eggs")
    await expect(member.getByText(owner.nickname + " bought 1 item")).toBeVisible({
      timeout: 15000,
    })
    await complete(member).click()
    await expect(member.locator(".trip-row")).toHaveCount(2)
    await page.reload()
    await expect(page.locator(".trip-row")).toHaveCount(2)
    await expect(check(page, "Bread")).toBeVisible()
    await addItem(page, "Eggs")
    await expect(check(page, "Eggs")).not.toBeChecked()
    await expect(page.locator(".trip-row[open]")).toHaveCount(0)
  } finally {
    await member.close()
  }
})
test("simultaneous shoppers can both complete once even when both retry", async ({
  page,
  browser,
}) => {
  test.setTimeout(80000)
  const member = await browser.newPage({ viewport: page.viewportSize() })
  try {
    await share(page, member)
    await addItem(page, "Eggs")
    await addItem(page, "Bread")
    await addItem(page, "Milk")
    await member.reload()
    await Promise.all([
      page.getByRole("checkbox", { name: "Bread" }).click(),
      member.getByRole("checkbox", { name: "Eggs" }).click(),
    ])
    const readers = [page, member]
    for (const p of readers)
      await expect(p.getByRole("button", { name: "Complete my trip · 1" })).toBeEnabled()
    const status = await Promise.all(
      readers.map((p) =>
        p.evaluate(async () => {
          const endpoint = "/api/v1/grocery_lists/" + location.pathname.split("/").pop()
          const headers = {
            "X-Nutri-Client": "web",
            "Content-Type": "application/json",
            Accept: "application/json",
          }
          const { checkout } = await fetch(endpoint + "/grocery_items", { headers }).then((r) =>
            r.json(),
          )
          const submit = async () =>
            (
              await fetch(endpoint + "/trips", {
                method: "POST",
                referrerPolicy: "strict-origin",
                headers,
                body: JSON.stringify({ revision: checkout.revision }),
              })
            ).status
          return (await Promise.all([submit(), submit()])).sort()
        }),
      ),
    )
    expect(status).toEqual([
      [201, 409],
      [201, 409],
    ])
    await page.reload()
    await expect(page.locator(".trip-row")).toHaveCount(2)
    await expect(page.getByRole("checkbox")).toHaveCount(1)
    await expect(page.getByRole("checkbox", { name: "Milk" })).not.toBeChecked()
    for (const row of await page.locator(".trip-row summary").all()) await row.click()
    await expect(page.locator(".trip-row li")).toHaveCount(2)
    expect((await page.locator(".trip-row li").allTextContents()).sort()).toEqual(["Bread", "Eggs"])
  } finally {
    await member.close()
  }
})
