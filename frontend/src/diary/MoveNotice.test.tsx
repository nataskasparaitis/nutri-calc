import { fireEvent, render, screen } from "@testing-library/react"
import { afterEach, beforeEach, it, expect, vi } from "vitest"
import { MoveNotice } from "./MoveNotice"

beforeEach(() => {
  vi.useFakeTimers()
})
afterEach(() => {
  vi.useRealTimers()
})

it("dismisses a successful move after five seconds, restarting when focus or hover ends", () => {
  const dismiss = vi.fn()
  render(
    <MoveNotice dismiss={dismiss} busy={false} autoHide>
      <button>Undo</button>
    </MoveNotice>,
  )
  const notice = screen.getByRole("status")
  const undo = screen.getByText("Undo")
  vi.advanceTimersByTime(4999)
  expect(dismiss).not.toHaveBeenCalled()
  fireEvent.focus(undo)
  vi.advanceTimersByTime(6000)
  fireEvent.pointerEnter(notice, { pointerType: "mouse" })
  fireEvent.blur(undo)
  vi.advanceTimersByTime(6000)
  expect(dismiss).not.toHaveBeenCalled()
  fireEvent.pointerLeave(notice)
  vi.advanceTimersByTime(5000)
  expect(dismiss).toHaveBeenCalledTimes(1)
})
it("does not expire an error or a replacement while saving", () => {
  const dismiss = vi.fn()
  const { rerender } = render(
    <MoveNotice dismiss={dismiss} busy={false} autoHide>
      Moved
    </MoveNotice>,
  )
  rerender(
    <MoveNotice dismiss={dismiss} busy autoHide={false}>
      Saving
    </MoveNotice>,
  )
  vi.advanceTimersByTime(10000)
  expect(screen.queryByLabelText("Dismiss")).toBeNull()
  rerender(
    <MoveNotice dismiss={dismiss} busy={false} autoHide={false}>
      Error
    </MoveNotice>,
  )
  vi.advanceTimersByTime(10000)
  expect(dismiss).not.toHaveBeenCalled()
  fireEvent.click(screen.getByLabelText("Dismiss"))
  expect(dismiss).toHaveBeenCalledTimes(1)
})
