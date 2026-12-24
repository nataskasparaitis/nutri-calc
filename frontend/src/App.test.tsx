import { render, screen } from "@testing-library/react"
import userEvent from "@testing-library/user-event"
import { it, expect, vi } from "vitest"
import { App } from "./App"
it("navigates through actual links", async () => {
  vi.spyOn(window, "scrollTo").mockImplementation(() => {})
  render(<App />)
  expect(screen.getByRole("navigation")).toHaveTextContent("Diary")
  await userEvent.click(screen.getByRole("link", { name: "Foods" }))
  expect(screen.getByRole("heading", { name: "Foods" })).toBeVisible()
})
