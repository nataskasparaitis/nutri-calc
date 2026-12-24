import { it, expect } from "vitest"
import { externalImage } from "./external"
it("limits catalog images to HTTPS without credentials", () => {
  for (const value of [
    null,
    "/relative",
    "http://host",
    "javascript:alert(1)",
    "https://secret@host.test",
  ])
    expect(externalImage(value)).toBeUndefined()
  expect(externalImage("https://example.test/fruit.png")).toBe("https://example.test/fruit.png")
})
