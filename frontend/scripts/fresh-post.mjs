// Fresh Post loads its public dish descriptions after choosing a location.
import { chromium } from "@playwright/test"
import process from "node:process"
import { setTimeout as pause } from "node:timers/promises"

const host = "https://freshpost.lt"
const id = /^[\da-f-]{36}$/
const browser = await chromium.launch()

async function menu(path, endpoint) {
  const page = await browser.newPage({ locale: "lt-LT" })
  try {
    const [response] = await Promise.all([
      page.waitForResponse((r) => r.url() === "https://ss.dserve.app/api/qr/" + endpoint && r.ok()),
      page.goto(host + path, { waitUntil: "domcontentloaded" }),
    ])
    return await response.json()
  } finally {
    await page.close()
  }
}

try {
  const { venues } = await menu("/", "group")
  const results = new Map()
  for (const { tabletId, restaurantDisplayTitle } of venues) {
    if (!id.test(tabletId) || /ZenBowl/i.test(restaurantDisplayTitle)) continue
    await pause(1200)
    const { products } = await menu("/" + tabletId + "/restaurants", "catalog")
    for (const { id: productId, title, description, images } of products) {
      if (!id.test(productId) || results.has(productId)) continue
      results.set(productId, {
        id: productId,
        venue: tabletId,
        title,
        description,
        photo: images?.[0],
      })
    }
  }
  process.stdout.write(JSON.stringify([...results.values()]))
} finally {
  await browser.close()
}
