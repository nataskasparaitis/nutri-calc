import { render, screen } from "@testing-library/react"
import { it, expect } from "vitest"
import { App } from "./App"
it("identifies the app", () => {
  render(<App />)
  expect(screen.getByRole("main")).toHaveTextContent("NutriCalc")
})
