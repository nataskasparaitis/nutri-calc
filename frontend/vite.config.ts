import { defineConfig } from "vitest/config"
import react from "@vitejs/plugin-react"
const proxy = {
  "/api": {
    target: process.env.BROWSER_TEST === "1" ? "http://127.0.0.1:3101" : "http://127.0.0.1:3000",
  },
}
export default defineConfig({
  plugins: [react()],
  envDir: false,
  server: { proxy, strictPort: true },
  preview: { proxy, strictPort: true },
  test: {
    environment: "jsdom",
    setupFiles: ["./tests/setup.ts"],
    include: ["src/**/*.test.{ts,tsx}"],
    restoreMocks: true,
    unstubGlobals: true,
  },
})
