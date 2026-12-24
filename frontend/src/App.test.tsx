import { render, screen } from "@testing-library/react"
import userEvent from "@testing-library/user-event"
import { it, expect, vi } from "vitest"
import { App } from "./App"
it("waits for the session, retries network errors, supports password managers and shows login errors", async () => {
  const fetch = vi
    .fn()
    .mockRejectedValueOnce(new Error())
    .mockImplementation(() => Promise.resolve(new Response(null, { status: 401 })))
  vi.stubGlobal("fetch", fetch)
  const user = userEvent.setup()
  render(<App />)
  expect(screen.queryByRole("navigation")).toBeNull()
  await user.click(await screen.findByText("Try again"))
  await user.click(await screen.findByText("Create an account"))
  expect(screen.getByLabelText("Password")).toHaveAttribute("autocomplete", "new-password")
  expect(screen.getByLabelText("Nickname")).toHaveAttribute("minlength", "3")
  await user.click(screen.getByRole("button", { name: "Sign in" }))
  await user.type(screen.getByLabelText("Email"), "member@example.test")
  await user.type(screen.getByLabelText("Password"), "incorrect")
  await user.click(screen.getByRole("button", { name: "Sign in" }))
  expect(await screen.findByRole("alert")).toHaveTextContent("Incorrect")
  expect(screen.getByLabelText("Email")).toHaveValue("member@example.test")
})
