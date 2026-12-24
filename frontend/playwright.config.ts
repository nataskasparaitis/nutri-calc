import { defineConfig } from "@playwright/test"
const baseURL = "http://127.0.0.1:4174"
export default defineConfig({
  testDir: "tests",
  use: { baseURL, trace: "off" },
  webServer: {
    command: "npm run dev -- --host 127.0.0.1 --port 4174",
    url: baseURL,
    env: { BROWSER_TEST: "1" },
  },
  projects: [
    { name: "desktop", use: { viewport: { width: 1440, height: 940 } } },
    {
      name: "phone",
      use: { viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true },
    },
  ],
})
