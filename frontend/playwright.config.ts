import { randomUUID } from "node:crypto"
import { defineConfig, devices } from "@playwright/test"
const baseURL = "http://127.0.0.1:4174"
process.env.BROWSER_PASSWORD ??= randomUUID()
const env = { BROWSER_TEST: "1", RAILS_ENV: "test", BROWSER_PASSWORD: process.env.BROWSER_PASSWORD }
export default defineConfig({
  testDir: "tests",
  testMatch: process.env.PERF_LAB === "1" ? "**/*.lab.ts" : "**/*.spec.ts",
  timeout: 45000,
  expect: { timeout: 8000 },
  use: {
    baseURL,
    trace: "off",
    screenshot: "off",
    video: "off",
    timezoneId: "Europe/Vilnius",
    locale: "en-GB",
  },
  workers: 2,
  reporter: [["list"]],
  webServer: [
    {
      command: "ruby spec/browser_server.rb",
      cwd: "..",
      url: "http://127.0.0.1:3101/up",
      env,
      timeout: 120000,
    },
    // Test preview serves the existing build on its own strict loopback port, even during a desktop trial.
    { command: "npm run preview -- --host 127.0.0.1 --port 4174 --bypass-lock", url: baseURL, env },
  ],
  projects: [
    { name: "desktop", use: { viewport: { width: 1440, height: 940 } } },
    {
      name: "phone",
      use: { viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true },
    },
    {
      name: "mobile-webkit",
      testMatch:
        process.env.PERF_LAB === "1"
          ? []
          : [
              "**/diary-row.spec.ts",
              "**/food-discovery.spec.ts",
              "**/release.spec.ts",
              "**/session.spec.ts",
              "**/catalog.spec.ts",
              "**/pack-portion.spec.ts",
              "**/nutrition-queue.spec.ts",
              "**/recipe-photos.spec.ts",
              "**/recipes.spec.ts",
              "**/recipe-adjustment.spec.ts",
              "**/ingredient-portions.spec.ts",
              "**/food-servings.spec.ts",
              "**/restaurant-menu.spec.ts",
            ],
      use: { ...devices["iPhone 13"], browserName: "webkit" },
    },
  ],
})
