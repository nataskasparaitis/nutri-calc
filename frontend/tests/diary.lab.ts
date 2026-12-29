import { test, expect } from "@playwright/test"
import { login } from "./helpers"

test("production diary performance", async ({ page, context }, info) => {
  test.setTimeout(240000)
  const mobile = info.project.name === "phone"
  await page.goto("/")
  await login(page)
  await page.goto("/foods")
  await page.getByLabel("Search foods").fill("Ruginė")
  await page.getByRole("button", { name: /Ruginė/ }).click()
  await page.getByRole("button", { name: "Log food", exact: true }).waitFor()
  const food = page.url().split("/foods/")[1]!.split("?")[0]
  const session = await context.newCDPSession(page)
  await session.send("Network.enable")
  await session.send("Emulation.setCPUThrottlingRate", { rate: mobile ? 4 : 1 })
  await session.send("Network.emulateNetworkConditions", {
    offline: false,
    latency: mobile ? 120 : 30,
    downloadThroughput: mobile ? 200000 : 1250000,
    uploadThroughput: 100000,
  })
  await page.addInitScript(() => {
    let lcp = 0,
      shift = 0
    new PerformanceObserver((list) => {
      for (const entry of list.getEntries()) lcp = entry.startTime
    }).observe({ type: "largest-contentful-paint", buffered: true })
    new PerformanceObserver((list) => {
      for (const e of list.getEntries()) {
        const entry = e as PerformanceEntry & { hadRecentInput: boolean; value: number }
        if (!entry.hadRecentInput) shift += entry.value
      }
    }).observe({ type: "layout-shift", buffered: true })
    Object.assign(window, { metrics: () => [lcp, shift] })
  })
  const runs: Record<string, number[][]> = {}
  let requests = 0
  page.on("request", () => requests++)
  for (let i = 0; i < 3; i++) {
    for (const [name, path, ready] of [
      ["daily", "/?date=2026-04-04", page.getByText("0 logged")],
      ["history", "/?date=2025-03-30", page.getByText("125 logged")],
      ["picker", "/foods", page.getByRole("button", { name: /Avižiniai/ })],
      ["food detail", "/foods/" + food, page.getByRole("button", { name: "Log food" })],
    ] as const) {
      await session.send("Network.clearBrowserCache")
      requests = 0
      await page.goto(path)
      await ready.waitFor()
      if (name === "daily" || name === "history") await page.getByText("Daily nutrition").waitFor()
      const readyAt = await page.evaluate(() => performance.now())
      await page.waitForTimeout(500)
      const values = await page.evaluate(() =>
        (window as Window & { metrics?: () => number[] }).metrics!(),
      )
      expect(values[0]).toBeGreaterThan(0)
      ;(runs[name] ??= []).push([...values, readyAt, requests])
      if (name === "picker") {
        const input = page.getByLabel("Search foods")
        requests = 0
        const start = Date.now()
        await input.pressSequentially("Rugin")
        // Sample each frame so Playwright's retry backoff doesn't dominate a short search.
        await page.waitForFunction(() => {
          const names = Array.from(
            document.querySelectorAll(".food-tile strong"),
            (el) => el.textContent,
          )
          return (
            names.some((name) => name?.includes("Ruginė")) &&
            !names.some((name) => name?.includes("Avižiniai"))
          )
        })
        await expect(page.getByRole("button", { name: /Avižiniai/ })).toHaveCount(0)
        ;(runs.search ??= []).push([Date.now() - start, requests])
      }
      if (name === "daily") {
        const next = page.getByLabel("Next day")
        await next.click()
        await ready.waitFor()
        requests = 0
        const start = Date.now()
        await page.getByLabel("Previous day").click()
        await expect(page.getByLabel("Diary date")).toHaveValue("2026-04-04")
        await ready.waitFor()
        ;(runs.warm ??= []).push([Date.now() - start, requests])
      }
    }
  }
  for (const [name, series] of Object.entries(runs)) {
    const median = series[0]!.map(
      (_, index) => series.map((row) => row[index]!).sort((a, b) => a - b)[1],
    )
    console.log("MEDIAN", info.project.name, name, JSON.stringify(median))
  }
})
