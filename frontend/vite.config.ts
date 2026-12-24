import { randomBytes } from "node:crypto"
import { defineConfig } from "vitest/config"
import react from "@vitejs/plugin-react"
const headers = {
  "Content-Security-Policy":
    "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' https:; object-src 'none'",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "Cache-Control": "no-store",
}
// Vite injects a refresh script in development only.
const nonce = randomBytes(24).toString("base64")
const devHeaders = {
  ...headers,
  "Content-Security-Policy":
    headers["Content-Security-Policy"] + "; script-src 'self' 'nonce-" + nonce + "'",
}
const proxy = {
  "/api": {
    target: process.env.BROWSER_TEST === "1" ? "http://127.0.0.1:3101" : "http://127.0.0.1:3000",
  },
}
export default defineConfig({
  plugins: [react()],
  envDir: false,
  build: { manifest: true },
  html: { cspNonce: process.env.NODE_ENV === "production" ? undefined : nonce },
  server: { proxy, strictPort: true, headers: devHeaders, cors: false },
  preview: { proxy, strictPort: true, headers, cors: false },
  test: {
    environment: "jsdom",
    setupFiles: ["./tests/setup.ts"],
    include: ["src/**/*.test.{ts,tsx}"],
    restoreMocks: true,
    unstubGlobals: true,
  },
})
