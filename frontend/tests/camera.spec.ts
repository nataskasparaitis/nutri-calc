import { test, expect } from "@playwright/test"
import { isolated, register } from "./helpers"
test("barcode camera handles denial, cancellation, hidden tabs and one valid scan without uploading", async ({
  page,
}) => {
  await isolated(page)
  await page.addInitScript(() => {
    let starts = 0
    const root = document.documentElement
    function report(n: string) {
      const el = root ?? document.documentElement
      el.dataset[n] = String(Number(el.dataset[n] ?? 0) + 1)
    }
    Object.defineProperty(navigator, "mediaDevices", {
      value: {
        getUserMedia: async () => {
          report("started")
          if (++starts === 1) throw new DOMException("Denied", "NotAllowedError")
          return { getTracks: () => [{ stop: () => report("stopped") }] }
        },
      },
    })
    Object.defineProperty(HTMLMediaElement.prototype, "srcObject", { set() {} })
    HTMLMediaElement.prototype.play = async () => {}
    Object.defineProperty(window, "BarcodeDetector", {
      value: class {
        static async getSupportedFormats() {
          return ["ean_8", "ean_13"]
        }
        async detect() {
          return [{ rawValue: starts >= 4 ? "01234565" : "00000000" }]
        }
      },
    })
  })
  let count = 0
  await page.route("**/barcode_lookup?*", (route) => {
    count++
    expect(route.request().url()).toMatch(/barcode_lookup\?barcode=01234565$/)
    return route.fulfill({ json: { status: "not_found" } })
  })
  await page.goto("/foods")
  await register(page)
  const btn = (name: string) => page.getByRole("button", { name, exact: true })
  await btn("Scan or look up barcode").click()
  const root = page.locator("html")
  await expect(root).not.toHaveAttribute("data-started", /.+/)
  await btn("Scan with camera").click()
  await expect(page.getByText(/permission was denied/)).toBeVisible()
  await btn("Retry camera").click()
  await expect(root).toHaveAttribute("data-started", "2")
  await btn("Cancel scan").click()
  await expect(root).toHaveAttribute("data-stopped", "1")
  await btn("Scan with camera").click()
  await expect(root).toHaveAttribute("data-started", "3")
  await page.evaluate(() => window.dispatchEvent(new Event("pagehide")))
  await expect(root).toHaveAttribute("data-stopped", "2")
  await btn("Scan with camera").click()
  await expect(btn("Check Open Food Facts")).toBeVisible()
  await expect(root).toHaveAttribute("data-stopped", "3")
  await expect(page.getByLabel("Product barcode")).toHaveValue("01234565")
  expect(count).toBe(1)
})

test("camera fallback decodes a generated EAN-13 on device", async ({ page }) => {
  await isolated(page)
  await page.addInitScript(() => {
    Object.defineProperty(window, "BarcodeDetector", { value: undefined })
    Object.defineProperty(navigator, "mediaDevices", {
      value: {
        getUserMedia: async () => {
          const canvas = document.createElement("canvas")
          canvas.width = 480
          canvas.height = 240
          const ctx = canvas.getContext("2d")!
          const left = [
            "0001101",
            "0011001",
            "0010011",
            "0111101",
            "0100011",
            "0110001",
            "0101111",
            "0111011",
            "0110111",
            "0001011",
          ]
          // For a leading zero, all first-half symbols use odd parity.
          const digits = (s: string) => [...s].map((c) => left[Number(c)]).join("")
          const bars =
            "101" +
            digits("123456") +
            "01010" +
            digits("789012").replace(/[01]/g, (c) => (c === "0" ? "1" : "0")) +
            "101"
          const stream = canvas.captureStream(10)
          function draw() {
            ctx.fillStyle = "white"
            ctx.fillRect(0, 0, 480, 240)
            ctx.fillStyle = "black"
            for (let i = 0; i < bars.length; i++)
              if (bars[i] === "1") ctx.fillRect(50 + 4 * i, 15, 4, 210)
            if (stream.active) requestAnimationFrame(draw)
          }
          draw()
          return stream
        },
      },
    })
  })
  await page.goto("/foods")
  await register(page)
  await page.getByRole("button", { name: "Scan or look up barcode" }).click()
  await page.getByText("Scan with camera").click()
  // The underlying reader can return the equivalent 12-digit UPC-A.
  await expect(page.getByLabel("Product barcode")).toHaveValue(/^0?123456789012$/)
  await expect(page.getByText("Check Open Food Facts")).toBeVisible()
})
