import { useEffect, useRef } from "react"
import { MemoryRouter } from "react-router-dom"
import { render, screen } from "@testing-library/react"
import { afterEach, expect, it, vi } from "vitest"
import { Shell } from "./Shell"

afterEach(() => {
  vi.unstubAllGlobals()
})

function DiaryAction() {
  const button = useRef<HTMLButtonElement>(null)
  useEffect(() => {
    button.current?.focus()
  }, [])
  return <button ref={button}>Undo</button>
}

it("keeps focus on a diary action focused as soon as the route appears", () => {
  vi.stubGlobal("scrollTo", vi.fn())
  render(
    <MemoryRouter>
      <Shell sections={["/"]}>
        <DiaryAction />
      </Shell>
    </MemoryRouter>,
  )
  expect(screen.getByRole("button", { name: "Undo" })).toHaveFocus()
})
